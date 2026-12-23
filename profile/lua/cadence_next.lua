-- Keep only a reference to a public suggestion, never a copy of the commit.
local pairs_by_term = {
  GitHub={"cangku","仓库"}, Git={"fenzhi","分支"}, Docker={"rongqi","容器"},
  ChatGPT={"duihua","对话"}, Codex={"renwu","任务"}, Claude={"code","Code"},
  Notion={"shujuku","数据库"}, Obsidian={"biji","笔记"}, Markdown={"wendang","文档"},
  API={"jiekou","接口"}, ["向量"]={"shujuku","数据库"}, ["大语言"]={"moxing","模型"},
  ["提示"]={"ci","词"}, ["知识"]={"tupu","图谱"}, ["上下文"]={"chuangkou","窗口"},
  ["单元"]={"ceshi","测试"}, ["代码"]={"shencha","审查"}, ["拉取"]={"qingqiu","请求"},
  ["版本"]={"kongzhi","控制"}, ["依赖"]={"guanli","管理"}, ["分布式"]={"xitong","系统"},
}
local M = {}
function M.init(env)
  -- Only index explicitly saved phrases. Ambiguous prefixes never displace a candidate.
  env.prefix = {}
  local file = io.open(rime_api.get_user_data_dir().."/custom_phrase.txt","r")
  if file then
    for line in file:lines() do
      local term, code = line:match("^([^#%s][^%s]*)%s+([a-z]+)%s")
      if code and #code <= 64 then
        for i = 3, #code - 1 do
          local prefix = code:sub(1,i)
          local old = env.prefix[prefix]
          if old == nil then env.prefix[prefix] = term
          elseif old ~= term then env.prefix[prefix] = false end
        end
        env.prefix[code] = false
      end
    end
    file:close()
  end
  env.conn = env.engine.context.commit_notifier:connect(function(ctx)
    env.next_word = pairs_by_term[ctx:get_commit_text()]
    env.expiry = os.time() + 15
  end)
end
function M.fini(env)
  env.conn:disconnect()
end
function M.func(input, env)
  if env.engine.context:get_option("ascii_mode") then
    for c in input:iter() do yield(c) end
    return
  end
  local word, code = env.next_word, env.engine.context.input
  if word and (os.time() > env.expiry or word[1]:sub(1,#code) ~= code) then
    env.next_word, word = nil, nil
  end
  local first = true
  for cand in input:iter() do
    if first then
      first = false
      local ctx = env.engine.context
      local result = ctx:get_property("cadence_result") or ""
      local status = ctx:get_property("cadence_status") or ""
      if #status > 0 then cand.comment = " "..status end
      yield(cand)
      if #result > 0 and cand.text ~= result then
        yield(Candidate("cadence_ai",0,#code,result," ✦"))
      end
      local personal = env.prefix[code]
      if personal and personal ~= cand.text and personal ~= result and cand.start == 0 then
        yield(Candidate("cadence_personal",0,#code,personal,""))
      end
      if word and #code >= 2 and cand.text ~= word[2] then
        yield(Candidate("cadence",0,#code,word[2]," "))
      end
    else
      yield(cand)
    end
  end
end
return M
