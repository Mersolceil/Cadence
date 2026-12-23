-- Optional shortcut. A repeated press reads the same request and never retries.
local M = {}
local function reset(env)
  env.request = nil
  local ctx = env.engine.context
  ctx:set_property("cadence_status","")
  ctx:set_property("cadence_result","")
end
local function display(ctx, status, result)
  ctx:set_property("cadence_status", status)
  ctx:set_property("cadence_result", result or "")
  ctx:refresh_non_confirmed_composition()
end
function M.init(env)
  env.enabled = env.engine.schema.config:get_bool("cadence/inline")
  if not env.enabled then return end
  local ctx = env.engine.context
  env.commit = ctx.commit_notifier:connect(function() reset(env) end)
  env.change = ctx.update_notifier:connect(function(c)
    if env.request and env.request.code ~= c.input then reset(env) end
  end)
end
function M.fini(env)
  if not env.enabled then return end
  env.commit:disconnect()
  env.change:disconnect()
end
function M.func(key,env)
  if key:release() then return 2 end
  local ctx, k = env.engine.context, key:repr()
  if k == "Control+j" or k == "Control+k" or k == "Tab" or k == "Shift+Tab" then
    return 0 -- kRejected: pass through to the host app
  end
  if not env.enabled or k ~= "Control+semicolon" then return 2 end
  local r, now = env.request, os.time()
  local code = ctx.input
  if not ctx:has_menu() or #code < 2 or #code > 64 or not code:match("^[a-z]+$") then return 2 end
  if r and r.code == code and r.id then
    if r.finished then return 1 end
    local file = io.open(rime_api.get_user_data_dir().."/.cadence-"..r.id,"r")
    if file then
      local answer = file:read("*l") or ""
      file:close()
      os.remove(rime_api.get_user_data_dir().."/.cadence-"..r.id)
      r.finished = true
      if answer:sub(1,1) == "+" and #answer > 1 then
        display(ctx,"",answer:sub(2))
      else
        display(ctx,answer:sub(2))
      end
    elseif now - r.time > 18 then
      r.finished = true
      display(ctx,"未返回 · 请检查 Cadence")
    else
      display(ctx,"查询中 · ⌃; 查看")
    end
    return 1
  end
  r = {code=code,time=now}
  env.request = r
  local id = tostring(now)..string.format("%08x",math.random(0,0x7fffffff))
  -- Duplicate stdin before forking. Only a numeric/hex request ID is in argv.
  local pipe = io.popen('exec 3<&0; "$HOME/Applications/Cadence.app/Contents/MacOS/Cadence" --inline '..id..' <&3 >/dev/null 2>&1 &',"w")
  if pipe then
    pipe:write(code,"\n")
    pipe:close()
    r.id,r.time = id,now
    display(ctx,"查询中 · ⌃; 查看")
  else
    display(ctx,"请检查 Cadence 安装")
  end
  return 1
end
return M
