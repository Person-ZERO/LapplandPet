// dsh-closure-pet — 宿主：事件订阅
//
// 把 DSH 的事件流折叠成 runtime 里的「当前值 + 计数器」：
//   session/event          → turn/start、tool/call、turn/end、assistant/message（计费）
//   agent/assistant-stream → thinking / outputting
//   tools/result           → 工具成功/失败计数、ask_user_question 回答
//   agent/error            → 错误提示来源
//   agent/status           → agent 是否在跑

import { costOf, tokenCount } from './billing.js'

/** DSH turn/end 原因 → 前端约定的三种终态。 */
function normalizeTurnEndKind(kind) {
  if (kind === 'completed') return 'completed'
  if (kind === 'error' || kind === 'max-tokens' || kind === 'timeout') return 'error'
  return 'interrupted'
}

/** DSH user/message 的 content 可能是字符串、段落数组或单个对象，统一抽成纯文本。 */
function textOfContent(content) {
  if (typeof content === 'string') return content
  if (Array.isArray(content)) {
    return content.map((part) => {
      if (typeof part === 'string') return part
      if (!part || typeof part !== 'object') return ''
      return String(part.text || part.content || '')
    }).join(' ')
  }
  if (content && typeof content === 'object') return String(content.text || content.content || '')
  return ''
}

export function registerEvents(root, store) {
  const { runtime, bump, setWork, noteSpend } = store

  // 会话事件：回合边界、结构化提问、计费
  try {
    root.on('session/event', (session, event) => {
      try {
        if (!event) return
        if (event.type === 'user/message') {
          const d = event.data || {}
          const kind = d.source && d.source.kind
          // 只记博士本人发的消息，跳过注入的上下文/指令
          if (kind && kind !== 'user') return
          const text = textOfContent(d.content).replace(/\s+/g, ' ').trim()
          if (text) {
            runtime.recentUser = text.slice(0, 200)
            runtime.recentUserAt = Date.now()
            bump()
          }
          return
        }
        if (event.type === 'turn/start') {
          if (!session?.subagent) {
            runtime.turnStartSeq++
            runtime.userInput.scene = null
          }
          runtime.turnActive = true
          runtime.agentRunning = true
          setWork('thinking')
          bump()
          return
        }
        if (event.type === 'tool/call') {
          const d = event.data || {}
          if (d.name === 'ask_user_question' && !session?.subagent) {
            runtime.userInput.seq++
            runtime.userInput.scene = 'question'
            bump()
          }
          return
        }
        if (event.type === 'turn/end') {
          const d = event.data || {}
          const reason = d.reason || {}
          const kind = normalizeTurnEndKind(reason.kind)
          runtime.turnEndSeq++
          runtime.turnEnd = {
            seq: runtime.turnEndSeq,
            kind,
            turn: typeof d.turn === 'number' ? d.turn : null,
            at: Date.now(),
            errorSeq: kind === 'error' ? runtime.errors.count : 0,
            reason: kind === 'error'
              ? runtime.errors.message
              : kind === 'interrupted'
                ? (reason.kind === 'aborted'
                  ? '本轮被中断'
                  : String(reason.message || reason.kind || '本轮被中断')).slice(0, 120)
                : '',
          }
          runtime.turnActive = false
          runtime.agentRunning = false
          setWork('idle')
          bump()
          return
        }
        if (event.type !== 'assistant/message') return
        const d = event.data || {}
        const usage = d.usage
        if (!usage) return
        const model = d.message && d.message.source && d.message.source.model
        const provider = d.message && d.message.source && d.message.source.provider
        noteSpend(costOf(usage, model, event.time || Date.now()), tokenCount(usage), d.turn,
          { provider, model })
      } catch (err) { /* 计费/事件失败不影响宿主 */ }
    })
  } catch (err) { console.warn('[closure-pet] 无法订阅 session/event：' + String((err && err.message) || err)) }

  // 模型流：start / reasoning-delta = 思考，text-delta = 输出，end = 收尾
  try {
    root.on('agent/assistant-stream', (payload) => {
      try {
        const frame = payload && payload.frame
        if (!frame) return
        if (frame.type === 'start') {
          runtime.agentRunning = true
          runtime.turnActive = true
          setWork('thinking')
          return
        }
        if (frame.type === 'end') {
          if (runtime.workMode === 'outputting') setWork('thinking')
          return
        }
        const chunk = frame.chunk
        if (!chunk) return
        if (chunk.type === 'text-delta') {
          runtime.outputUntil = Date.now() + 800
          setWork('outputting')
        } else if (chunk.type === 'reasoning-delta') {
          setWork('thinking')
        } else if (chunk.type === 'finish') {
          runtime.outputUntil = 0
        }
      } catch (err) { /* 事件处理失败不影响宿主 */ }
    })
  } catch (err) { console.warn('[closure-pet] 无法订阅 agent/assistant-stream：' + String((err && err.message) || err)) }

  // 工具结果：失败原因、成功计数；ask_user_question 的返回代表用户已作答
  try {
    root.on('tools/result', (exec, result) => {
      try {
        const name = String((exec && exec.name) || '')
        if (name === 'ask_user_question' && !(result && result.isError)) {
          runtime.userInput.seq++
          runtime.userInput.scene = 'answer'
          bump()
          return
        }
        if (result && result.isError) {
          runtime.tools.fail++
          runtime.tools.lastFailAt = Date.now()
          runtime.tools.lastFailName = name
          const failure = result.error || {}
          runtime.tools.lastFailReason = String(failure.message || (failure.info && failure.info.code) || '').slice(0, 60)
          runtime.tools.lastFailMessage = runtime.tools.lastFailReason
        } else {
          runtime.tools.ok++
          runtime.tools.lastOkAt = Date.now()
        }
        bump()
      } catch (err) {}
    })
  } catch (err) { console.warn('[closure-pet] 无法订阅 tools/result：' + String((err && err.message) || err)) }

  // 模型/轮次级错误：给气泡一个"出错"来源
  try {
    root.on('agent/error', (payload) => {
      try {
        const err0 = payload && payload.error
        let message = ''
        if (err0 && typeof err0 === 'object') message = String(err0.message || err0.code || '')
        else message = String(err0 || '')
        runtime.errors.count++
        runtime.errors.lastAt = Date.now()
        runtime.errors.message = message.slice(0, 60)
        bump()
      } catch (err) {}
    })
  } catch (err) { console.warn('[closure-pet] 无法订阅 agent/error：' + String((err && err.message) || err)) }

  // agent 状态：idle 时收尾（切回基础层）
  try {
    root.on('agent/status', (payload) => {
      try {
        const running = payload && payload.status === 'running'
        runtime.agentRunning = !!running
        if (!running) {
          runtime.turnActive = false
          if (runtime.workMode !== 'idle') setWork('idle')
        }
        bump()
      } catch (err) {}
    })
  } catch (err) { console.warn('[closure-pet] 无法订阅 agent/status：' + String((err && err.message) || err)) }
}
