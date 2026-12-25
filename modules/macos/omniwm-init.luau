--!strict
-- niriのmaximize-columnに相当する。OmniWMのtoggleContainerFullPrimarySpanは、
-- 全幅で開いたcolumnの戻り先も全幅になるので、戻り先の幅をここで持つ
local defaultSpan = 0.5
local savedSpans: { [string]: number } = {}

omniwm.keymap.set("Shift+Command+F", function(ctx: ConfigContext)
  for _, window in ctx.workspaceWindows or {} do
    local span = window.columnSpan
    if window.id == ctx.windowId and span and not window.floating then
      local target = 1
      if span < 0.99 then
        savedSpans[window.id] = span
      else
        target = savedSpans[window.id] or defaultSpan
      end
      omniwm.dispatch("window", "set-container-primary-span", window.id, string.format("%.3f%%", target * 100))
      return
    end
  end
end, { reads = { "workspaceWindows", "details" }, label = "Toggle Full Width" })
