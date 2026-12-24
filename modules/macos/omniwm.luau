--!strict
-- niriの挙動に寄せた設定。書いていないkeyはOmniWMの既定値になる
local settings: OmniWMSettings = {
  -- 既定の最小サイズのルールに、niriのwindows.kdlと同じPiPのfloatを足す
  -- appRulesは要素単位でmergeされず丸ごと置き換わるので、既定のルールも全部書く
  appRules = {
    {
      bundleId = "org.mozilla.firefox",
      id = "01D500CA-7907-86B3-82D9-2367256967FE",
      layout = "float",
      titleRegex = "^Picture[- ]in[- ]Picture$",
    },
    {
      bundleId = "com.brave.Browser",
      id = "01F1CEAE-458D-8274-B26B-88BE51154A2A",
      layout = "float",
      titleRegex = "^Picture[- ]in[- ]Picture$",
    },
    {
      bundleId = "com.openai.codex",
      id = "6A31F08A-4051-4354-B439-42F4C71894A3",
      minHeight = 600,
      minWidth = 800,
    },
    {
      bundleId = "com.eltima.cmd1.pro.mas",
      id = "4BA546DA-2875-4BEF-B13F-1539E833B1A0",
      minHeight = 550,
      minWidth = 950,
    },
    {
      bundleId = "com.google.Chrome",
      id = "486CEFA6-69AA-4A3C-AF27-BCD38F4F138B",
      minHeight = 375,
      minWidth = 500,
    },
    {
      bundleId = "dev.zed.Zed",
      id = "979F05F4-FFA2-4EDD-B23F-08A9944C759F",
      minHeight = 240,
      minWidth = 360,
    },
    {
      bundleId = "com.apple.Safari",
      id = "81426D13-C1A5-475E-AFBC-00BBA05042D0",
      minHeight = 220,
      minWidth = 574,
    },
    {
      bundleId = "app.zen-browser.zen",
      id = "1CF39647-F30D-4E76-9686-79B551F1B094",
      minHeight = 495,
      minWidth = 500,
    },
    {
      bundleId = "org.mozilla.firefox",
      id = "005C00D3-F665-47F8-BDAE-D80790E9E46B",
      minHeight = 120,
      minWidth = 500,
    },
    {
      bundleId = "company.thebrowser.dia",
      id = "C21156B1-0224-4998-97E3-8F4FA65B9F3B",
      minHeight = 420,
      minWidth = 500,
    },
    {
      bundleId = "com.spotify.client",
      id = "2DE9390B-0DB4-4D0C-9ABA-06F76F1D4EA9",
      minHeight = 600,
      minWidth = 800,
    },
    {
      bundleId = "com.hnc.Discord",
      id = "AF752D95-8497-4844-BE20-4C93E73BAEF2",
      minHeight = 500,
      minWidth = 800,
    },
    {
      bundleId = "com.mitchellh.ghostty",
      id = "7876C9EF-437E-4D4F-9C27-B1B02F4AABCE",
      minHeight = 48,
      minWidth = 90,
    },
    {
      bundleId = "com.microsoft.Outlook",
      id = "8ECAB78B-BCDD-4245-BC25-1609A49B1C86",
      minHeight = 650,
      minWidth = 930,
    },
    {
      bundleId = "com.apple.MobileSMS",
      id = "552FB77D-BF0E-4737-90A6-B5BC6986C579",
      minHeight = 320,
      minWidth = 660,
    },
  },
  -- niriのfocus-ring / border offに合わせる
  borders = {
    enabled = false,
  },
  focus = {
    followsWindowToMonitor = true,
  },
  gaps = {
    size = 0,
  },
  general = {
    animationsEnabled = false,
    updateChecksEnabled = false,
  },
  -- niriのtouchpadと同じく、3本指の横でcolumn、縦でワークスペースを移動する
  gestures = {
    workspaceSwipeEnabled = true,
  },
  -- niriのbinds.kdlに対応するものだけを割り当てる。niriのAltはCommandにする
  -- hotkeysを書くと、ここにないactionは割り当てなしになる（palette・overviewの中の操作は既定のまま）
  hotkeys = {
    { id = "toggleOverview", binding = "Command+O" },
    { id = "closeFocusedWindow", binding = "Command+Q" },
    { id = "focus.left", binding = "Command+H" },
    { id = "focus.down", binding = "Command+J" },
    { id = "focus.up", binding = "Command+K" },
    { id = "focus.right", binding = "Command+L" },
    { id = "moveColumn.left", binding = "Control+Command+H" },
    { id = "move.down", binding = "Control+Command+J" },
    { id = "move.up", binding = "Control+Command+K" },
    { id = "moveColumn.right", binding = "Control+Command+L" },
    -- OmniWMには方向指定のmonitor focusがないので、Jで前、Kで次のモニターにする
    { id = "focusMonitorPrevious", binding = "Shift+Command+J" },
    { id = "focusMonitorNext", binding = "Shift+Command+K" },
    { id = "moveWindowToMonitor.left", binding = "Control+Shift+Command+H" },
    { id = "moveWindowToMonitor.down", binding = "Control+Shift+Command+J" },
    { id = "moveWindowToMonitor.up", binding = "Control+Shift+Command+K" },
    { id = "moveWindowToMonitor.right", binding = "Control+Shift+Command+L" },
    -- ワークスペースは縦方向。下に送ると、なければ新しいワークスペースを作る
    { id = "switchWorkspace.next", binding = "Command+U" },
    { id = "switchWorkspace.previous", binding = "Command+I" },
    { id = "moveColumnToWorkspaceDown", binding = "Control+Command+U" },
    { id = "moveColumnToWorkspaceUp", binding = "Control+Command+I" },
    -- niriのconsume-or-expel-window-left / rightに相当する
    { id = "move.left", binding = "Command+Left Bracket" },
    { id = "move.right", binding = "Command+Right Bracket" },
    { id = "consumeWindowIntoColumn", binding = "Command+Comma" },
    { id = "expelWindowFromColumn", binding = "Command+Period" },
    { id = "toggleContainerFullPrimarySpan", binding = "Shift+Command+F" },
    { id = "toggleFullscreen", binding = "Control+Command+F" },
    { id = "toggleNativeFullscreen", binding = "Control+Shift+Command+F" },
    -- niriのtoggle-window-floatingに相当する
    { id = "toggleFocusedWindowFloating", binding = "Shift+Command+V" },
    { id = "resizeContainerPrimarySpan.shrink", binding = "Command+Minus" },
    { id = "resizeContainerPrimarySpan.grow", binding = "Command+Equal" },
    { id = "resizeWindowSecondarySpan.shrink", binding = "Shift+Command+Minus" },
    { id = "resizeWindowSecondarySpan.grow", binding = "Shift+Command+Equal" },
    { id = "undo", binding = "Option+Command+Z" },
    { id = "redo", binding = "Option+Shift+Command+Z" },
  },
  niri = {
    containerPrimarySpanPresets = { 0.5, 1 },
    defaultContainerPrimarySpan = 1,
    edgeGaps = false,
    resizeStepPercent = 10,
    -- niriと同じく、ウィンドウが1つでもdefaultの幅のまま置く
    singleWindowFit = "container_primary_span",
  },
  quakeTerminal = {
    enabled = false,
  },
  workspaceBar = {
    enabled = false,
    -- barを出さなくても効き、Cmd+U / Cmd+Iで空のワークスペースを飛ばす
    hideEmptyWorkspaces = true,
  },
  -- 各モニターの起点だけを置く。2以降は動的に作られる
  workspaces = {
    {
      id = "D3B72B6E-6620-4879-9978-CF9C2C5C8E2B",
      layoutType = "niri",
      monitorAssignment = {
        type = "main",
      },
      name = "1",
    },
    {
      id = "AE84D314-0295-4314-A95A-D770ABD37D32",
      layoutType = "niri",
      monitorAssignment = {
        type = "secondary",
      },
      name = "2",
    },
  },
}
return settings
