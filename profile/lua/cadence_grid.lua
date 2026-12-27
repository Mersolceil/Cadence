local M = {keys={}, rows={}}
local width = 5
function M.keys.init(env)
  local ctx = env.engine.context
  env.change = ctx.update_notifier:connect(function(c)
    if c.input ~= c:get_property("grid_code") then c:set_property("grid_code","") end
  end)
end
function M.keys.fini(env) env.change:disconnect() end
function M.keys.func(key,env)
  if key:release() then return 2 end
  local ctx,k = env.engine.context,key:repr()
  if not ctx:has_menu() or ctx:get_option("ascii_mode") then return 2 end
  if ctx:get_property("grid_code") ~= ctx.input then
    if k ~= "Down" and k ~= "Page_Down" and k ~= "equal" then return 2 end
    ctx:set_property("grid_code",ctx.input)
    ctx:refresh_non_confirmed_composition()
    return 1
  end
  local segment = ctx.composition:back()
  local i = segment.selected_index
  if k == "Escape" or (k == "Up" and i < width) then
    ctx:set_property("grid_code","")
    ctx:refresh_non_confirmed_composition()
    return 1
  end
  local step = ({Down=width,Up=-width,Left=-1,Right=1})[k]
  if step then
    -- Rime clamps an out-of-range highlight to the last candidate.
    if k == "Down" and not segment:get_candidate_at(i - i % width + width) then return 1 end
    if i + step >= 0 then ctx:highlight(i + step) end
    return 1
  end
  return 2
end
function M.rows.func(input,env)
  local ctx = env.engine.context
  local expanded = ctx:get_property("grid_code") == ctx.input
  local n,prev = 0,nil
  for c in input:iter() do
    -- Rime's uniquifier cannot see the pending candidate until we yield it.
    if not prev or prev.text ~= c.text then
      if prev then
        if n % width == 0 and n % env.engine.schema.page_size ~= 0 then
          prev.comment = prev.comment .. "\n"
        end
        yield(prev)
      end
      n = n+1
      if not expanded and n == width then yield(c); return end
      prev = c
    end
  end
  if prev then yield(prev) end
end
return M
