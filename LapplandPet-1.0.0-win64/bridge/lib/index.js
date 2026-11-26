// dsh-lappland-pet — DSH 宿主入口
// 1) 写 state.json（会话/余额/场景），供桌宠轮询；
// 2) 拉起桌宠 WPF 进程，DSH 退出时一并关闭。
import os from 'node:os'
import path from 'node:path'

import { createStore } from './store.js'
import { registerEvents } from './events.js'
import { createWriter } from './writer.js'
import { startPet, stopPet } from './pet.js'

export const name = 'dsh-lappland-pet'
export const inject = ['connection']

export function apply(root) {
  const dshHome = process.env.DSH_HOME || path.join(os.homedir(), '.dsh')
  const store = createStore({ dshHome })
  const writer = createWriter(dshHome)
  const runtime = store.runtime

  store.loadSpend()
  registerEvents(root, store)

  const cleanups = []
  const writeTimer = setInterval(() => { writer.write(runtime) }, 1000)
  cleanups.push(() => clearInterval(writeTimer))

  async function pollBalanceTick() {
    let account = null
    try {
      account = typeof root.get === 'function' ? root.get('deepseekAccount') : null
    } catch { account = null }
    try { await store.pollBalance(account) } catch { /* 余额失败保留旧值 */ }
  }
  setTimeout(pollBalanceTick, 2500)
  const balanceTimer = setInterval(pollBalanceTick, 60000)
  cleanups.push(() => clearInterval(balanceTimer))

  const pet = startPet()
  if (pet) cleanups.push(() => stopPet(pet))

  if (typeof root.effect === 'function') root.effect(() => () => { for (const fn of cleanups) { try { fn() } catch { /**/ } } })

  writer.write(runtime)
  console.info('[lappland-pet] 插件已启动 → ' + writer.file)
}
