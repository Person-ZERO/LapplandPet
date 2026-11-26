// 原子写 ~/.dsh/lappland-pet/state.json
import fs from 'node:fs'
import path from 'node:path'

export function createWriter(dshHome) {
  const dir = path.join(dshHome, 'lappland-pet')
  const file = path.join(dir, 'state.json')

  function write(runtime) {
    try {
      fs.mkdirSync(dir, { recursive: true })
      const tmp = file + '.tmp'
      fs.writeFileSync(tmp, JSON.stringify(snapshot(runtime), null, 2), 'utf8')
      fs.renameSync(tmp, file)
      return true
    } catch {
      return false
    }
  }

  return { write, file }
}

export function snapshot(r) {
  return {
    version: 1,
    updatedAt: Date.now(),
    seq: r.seq,
    workMode: r.workMode,
    agentRunning: r.agentRunning,
    turnStartSeq: r.turnStartSeq,
    turnEnd: r.turnEnd ? { seq: r.turnEnd.seq, kind: r.turnEnd.kind, reason: r.turnEnd.reason } : null,
    tools: {
      ok: r.tools.ok,
      fail: r.tools.fail,
      lastFailReason: r.tools.lastFailReason,
    },
    errors: { count: r.errors.count, message: r.errors.message },
    userInput: { seq: r.userInput.seq, scene: r.userInput.scene },
    recentUser: r.recentUser || '',
    topUpSeq: r.topUpSeq,
    balance: r.balance
      ? { ok: r.balance.ok, low: r.balance.low, total: r.balance.total, currency: r.balance.currency }
      : null,
    spend: {
      today: r.spend.today,
      tokensToday: r.spend.tokensToday,
      turnTokens: r.spend.turnTokens,
      turnAmount: r.spend.turnAmount,
    },
  }
}
