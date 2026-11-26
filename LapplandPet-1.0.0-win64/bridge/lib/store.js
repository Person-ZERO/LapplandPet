// dsh-lappland-bridge — 运行时状态（无设置、无路由）
//
// 与 dsh-closure-pet 的 store 同口径：seq 用计数器时间戳，前端靠计数器差分识别事件。
// 只保留桌宠需要的：工作态、事件计数器、工具/错误、余额、花费。

import fs from 'node:fs/promises'
import path from 'node:path'

import { bjDayKey } from './period.js'

export const LOW_THRESHOLD = 10
export const LOW_EXIT_RATIO = 1.2
export const TOPUP_DELTA = 5

export function createStore(opts) {
  const dshHome = opts.dshHome
  const spendPath = path.join(dshHome, 'lappland-pet', 'spend.json')

  const runtime = {
    seq: 0,
    workMode: 'idle',
    workSince: Date.now(),
    outputUntil: 0,
    agentRunning: false,
    tools: { ok: 0, fail: 0, lastOkAt: 0, lastFailAt: 0, lastFailName: '', lastFailMessage: '', lastFailReason: '' },
    errors: { count: 0, lastAt: 0, message: '' },
    turnStartSeq: 0,
    turnActive: false,
    userInput: { seq: 0, scene: null },
    turnEndSeq: 0,
    turnEnd: null,
    recentUser: '',
    recentUserAt: 0,
    topUpSeq: 0,
    topUpAt: 0,
    balance: null,
    balancePolls: 0,
    lastLow: false,
    lastTotal: null,
    spend: { day: bjDayKey(), today: 0, tokensToday: 0, turn: null, turnAmount: 0, turnTokens: 0, lastTurn: null },
  }

  function bump() { runtime.seq = Date.now() }

  function setWork(mode) {
    if (runtime.workMode === mode) return
    runtime.workMode = mode
    runtime.workSince = Date.now()
    bump()
  }

  let saveTimer = null
  function scheduleSave() {
    if (saveTimer) return
    saveTimer = setTimeout(async () => {
      saveTimer = null
      try {
        await fs.mkdir(path.dirname(spendPath), { recursive: true })
        await fs.writeFile(spendPath, JSON.stringify({ day: runtime.spend.day, today: runtime.spend.today, tokensToday: runtime.spend.tokensToday, lastTurn: runtime.spend.lastTurn }), 'utf8')
      } catch { /* 保存失败不影响统计 */ }
    }, 1500)
  }

  function noteSpend(cost, tokens, turn) {
    const sp = runtime.spend
    const day = bjDayKey()
    if (sp.day !== day) {
      sp.day = day
      sp.today = 0
      sp.tokensToday = 0
    }
    if (typeof turn === 'number' && turn !== sp.turn) {
      if (sp.turn !== null) sp.lastTurn = { turn: sp.turn, amount: Number(sp.turnAmount.toFixed(6)), tokens: sp.turnTokens }
      sp.turn = turn
      sp.turnAmount = 0
      sp.turnTokens = 0
    }
    sp.today += cost
    sp.tokensToday += tokens
    sp.turnAmount += cost
    sp.turnTokens += tokens
    bump()
    scheduleSave()
  }

  async function loadSpend() {
    try {
      const raw = JSON.parse(await fs.readFile(spendPath, 'utf8'))
      if (raw && raw.day === bjDayKey()) {
        runtime.spend.today = Number(raw.today) || 0
        runtime.spend.tokensToday = Number(raw.tokensToday) || 0
        runtime.spend.lastTurn = raw.lastTurn || null
      }
    } catch { /* 首次启动 */ }
  }

  const numOr = (v) => { const n = Number(v); return Number.isFinite(n) ? n : null }
  const walletSum = (list, currency) => list
    .filter((w) => w && String(w.currency || 'CNY') === currency && numOr(w.balance) !== null)
    .reduce((sum, w) => sum + Number(w.balance), 0)

  async function pollBalance(account) {
    if (!account || typeof account.getBalance !== 'function') {
      runtime.balance = { ok: false, stale: true, low: false, total: null, recharge: null, bonus: null, currency: 'CNY', fetchedAt: Date.now(), reason: 'no-account-service' }
      return
    }
    let result = null
    try {
      result = await account.getBalance({
        version: String(process.env.DSH_CLIENT_VERSION || process.env.DSH_VERSION || '') || 'unknown',
        locale: 'zh_CN',
        timezoneOffsetSeconds: -new Date().getTimezoneOffset() * 60,
      })
    } catch (err) {
      runtime.balance = { ...(runtime.balance || {}), ok: false, stale: true, fetchedAt: Date.now(), reason: 'getBalance error: ' + String((err && err.message) || err).slice(0, 120) }
      return
    }
    if (!result) {
      runtime.balance = { ok: false, stale: false, low: !!runtime.lastLow, total: null, recharge: null, bonus: null, currency: 'CNY', fetchedAt: Date.now(), signedOut: true }
      return
    }
    if (result.status !== 'ready') {
      runtime.balance = { ...(runtime.balance || {}), ok: false, stale: true, fetchedAt: Date.now(), reason: 'status=' + String(result.status) }
      return
    }
    const normal = Array.isArray(result.value) ? result.value : []
    const bonus = Array.isArray(result.bonusWallets) ? result.bonusWallets : []
    const all = normal.concat(bonus).filter((w) => w && numOr(w.balance) !== null)
    if (all.length === 0) {
      runtime.balance = { ...(runtime.balance || {}), ok: false, stale: true, fetchedAt: Date.now(), reason: 'no-wallets' }
      return
    }
    const currency = String((all.find((w) => String(w.currency) === 'CNY') || all[0]).currency || 'CNY')
    const recharge = walletSum(normal, currency)
    const bonusSum = walletSum(bonus, currency)
    const total = Number((recharge + bonusSum).toFixed(6))
    runtime.balancePolls++
    const prevLow = !!runtime.lastLow
    const low = prevLow ? total < LOW_THRESHOLD * LOW_EXIT_RATIO : total < LOW_THRESHOLD
    runtime.lastLow = low
    const recovered = runtime.lastTotal !== null && (total - runtime.lastTotal) >= TOPUP_DELTA
    if (recovered || (prevLow && !low)) {
      runtime.topUpSeq++
      runtime.topUpAt = Date.now()
    }
    runtime.lastTotal = total
    runtime.balance = { ok: true, stale: false, low, total, recharge: Number(recharge.toFixed(6)), bonus: Number(bonusSum.toFixed(6)), currency, fetchedAt: Date.now() }
    bump()
  }

  return { runtime, bump, setWork, noteSpend, loadSpend, pollBalance }
}
