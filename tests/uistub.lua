-- Minimal frame stubs so UI.lua can run outside the game.
tinsert = table.insert; tremove = table.remove
date = os.date
UIParent = {}
UISpecialFrames = {}
BackdropTemplateMixin = {}
SlashCmdList = {}
C_Timer = {
  After = function(_, fn) fn() end,
  NewTicker = function(_, fn) return { Cancel = function() end } end,
}
LAST_TEXT = nil
local function newObj(kind)
  local o = { scripts = {}, shown = false, kind = kind }
  local mt = {}
  mt.__index = function(t, k)
    if type(k) ~= 'string' or not k:match('^%u') then return nil end -- fields are nil, Methods are functions
    return function(self, ...)
      if k == "SetScript" then local name, fn = ...; self.scripts[name] = fn
      elseif k == "Show" then self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end
      elseif k == "Hide" then local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end
      elseif k == "IsShown" then return self.shown
      elseif k == "CreateFontString" then return newObj("FontString")
      elseif k == "CreateTexture" then return newObj("Texture")
      elseif k == "SetText" then self.text = ...; local s = ...; if self.kind == "FontString" and type(s) == "string" and (#s > 40) then LAST_TEXT = s end
      elseif k == "GetStringHeight" then return 14
      elseif k == "GetPoint" then return "CENTER", nil, "CENTER", 0, 0
      elseif k == "RegisterEvent" then local e = rawget(self, "evts") or {}; rawset(self, "evts", e); e[...] = true
      end
    end
  end
  return setmetatable(o, mt)
end
function CreateFrame(kind, name) local f = newObj(kind); if name then _G[name] = f end; ALL_FRAMES = ALL_FRAMES or {}; ALL_FRAMES[#ALL_FRAMES + 1] = f; return f end

GameTooltip = CreateFrame("GameTooltip")
