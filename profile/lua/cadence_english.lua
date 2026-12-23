-- English mode only. No network calls or persistent typing history.
local M = {keys={}, segment={}, words={}}
local lexicon
local common = {}
for word in ("programming development application computer language artificial intelligence "
    .."function configuration documentation environment repository algorithm assistant "
    .."hello world example thanks please because information system software project practice practical "
    .."database command keyboard terminal available research learning structure "
    .."network optimization science engineering university mathematics analysis"):gmatch("%a+") do
  common[word] = true
end
local function load()
  local dir = rime_api.get_user_data_dir()
  local list, seen = {}, {}
  for rank, name in ipairs({"custom_phrase.txt","cadence_terms.txt","en_dicts/en.dict.yaml","en_dicts/en_ext.dict.yaml"}) do
    local f = io.open(dir.."/"..name,"r")
    if f then
      for line in f:lines() do
        local word = line:match("^([a-zA-Z][a-zA-Z%.%-]+)\t")
        if word then
          local lower = word:lower()
          if not seen[lower] then
            seen[lower] = true
            list[#list+1] = lower.."\t"..rank..word
          end
        end
      end
      f:close()
    end
  end
  table.sort(list)
  return list
end

function M.segment.func(seg,env)
  if not env.engine.context:get_option("ascii_mode") then return true end
  local unit = Segment(0,#seg.input)
  unit.tags = Set{"cadence_en"}
  seg:add_segment(unit)
  return false
end

function M.words.func(input,seg,env)
  if not seg:has_tag("cadence_en") then return end
  local active = env.engine.context.composition:back()
  active.prompt = ""
  local literal = Candidate("literal",0,#input,input,"")
  if #input < 2 then yield(literal); return end
  lexicon = lexicon or load()
  local prefix = input:lower()
  local lo, hi = 1, #lexicon + 1
  while lo < hi do
    local mid = (lo+hi)//2
    if lexicon[mid] < prefix then lo = mid+1 else hi = mid end
  end
  local best = {}
  for i=lo,#lexicon do
    local item = lexicon[i]
    if item:sub(1,#prefix) ~= prefix then break end
    local rank,word = item:match("\t(%d)(.+)")
    if input == input:upper() then word = word:upper()
    elseif input:match("^[A-Z]") then word = word:gsub("^%l",string.upper) end
    if word ~= input then
      local score = tonumber(rank)*100 + #word - (common[word:lower()] and 40 or 0)
      local at = #best+1
      while at > 1 and best[at-1].score > score do at = at-1 end
      if at <= 4 then
        table.insert(best,at,{score=score,word=word})
        best[5] = nil
      end
    end
  end
  -- Preview only the suffix. The literal candidate still commits raw input.
  if best[1] and #best[1].word > #input then
    active.prompt = best[1].word:sub(#input+1)
  end
  yield(literal)
  for _,x in ipairs(best) do yield(Candidate("english",0,#input,x.word,"")) end
end

local function finish(env,suffix)
  local ctx = env.engine.context
  local text = ctx.input
  ctx:clear()
  env.engine:commit_text(text..suffix)
end
function M.keys.func(key,env)
  local ctx = env.engine.context
  if not ctx:get_option("ascii_mode") then env.shift=nil; return 2 end
  local k = key.keycode
  if k == 0xffe1 then
    if key:release() then
      if env.shift and env.engine.schema.config:get_string("ascii_composer/switch_key/Shift_L") ~= "noop" then
        if ctx:is_composing() then finish(env,"") end
        ctx:set_option("ascii_mode",false)
      end
      env.shift=nil
    else env.shift=true end
    return 1
  end
  env.shift=nil
  if key:release() then return 2 end
  if key:ctrl() or key:alt() or key:super() then
    if ctx:is_composing() then finish(env,"") end
    return 0
  end
  if (k>=65 and k<=90) or (k>=97 and k<=122) then
    if #ctx.input >= 64 then finish(env,"") end
    ctx:push_input(string.char(k))
    return 1
  end
  if not ctx:is_composing() then return 2 end
  if k==0xff08 then ctx:pop_input(1);return 1 end
  if k==0xff53 and ctx:has_menu() then
    if ctx:select(1) then return 1 end
  end
  if k>=32 and k<=126 then finish(env,string.char(k));return 1 end
  if k==0xffe2 then return 1 end
  finish(env,"")
  return 0
end
return M
