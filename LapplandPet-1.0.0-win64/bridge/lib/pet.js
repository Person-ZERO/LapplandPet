// 启动 / 关闭桌宠进程。
// 安装后的插件目录结构：
//   <plugin>/lib/pet.js
//   <plugin>/pet/LapplandPet.exe   ← scripts/install-plugin.ps1 从 dist 拷入
import { spawn } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

export function petPaths(here = path.dirname(fileURLToPath(import.meta.url))) {
  const pluginDir = path.resolve(here, '..')
  const petDir = path.join(pluginDir, 'pet')
  return { pluginDir, petDir, exe: path.join(petDir, 'LapplandPet.exe') }
}

/** @returns {import('node:child_process').ChildProcess | null} */
export function startPet(opts = {}) {
  const { exe, petDir } = petPaths(opts.here)
  if (!fs.existsSync(exe)) {
    console.warn('[lappland-pet] 未找到桌宠可执行文件，跳过启动：' + exe)
    return null
  }
  let child
  try {
    child = spawn(exe, [], { cwd: petDir, stdio: 'ignore', windowsHide: true })
  } catch (err) {
    console.warn('[lappland-pet] 启动桌宠失败：' + String((err && err.message) || err))
    return null
  }
  child.on('error', (err) => console.warn('[lappland-pet] 桌宠启动错误：' + String((err && err.message) || err)))
  child.on('exit', (code) => console.info('[lappland-pet] 桌宠进程退出 code=' + code))
  console.info('[lappland-pet] 桌宠已启动 pid=' + child.pid)
  return child
}

export function stopPet(child) {
  if (!child) return
  try { child.kill() } catch { /* 已退出 */ }
}
