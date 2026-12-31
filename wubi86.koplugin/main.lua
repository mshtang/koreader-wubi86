local UI = require("ui/uimanager")
local VK = require("ui/widget/virtualkeyboard")
local Widget = require("ui/widget/container/widgetcontainer")
local Language = require("ui/language")
local Font = require("ui/font")
local Dict = require("wubi_dict")
local Plugin = Widget:extend{ name = "wubi86" }
local settings = G_reader_settings
local pref = "wubi86_layout"
local dict

local layout = dofile("frontend/ui/data/keyboardlayouts/en_keyboard.lua")
local keys = layout.keys
local symbols = dofile("frontend/ui/data/keyboardlayouts/en_keyboard.lua").keys
for i = 1, 10 do
    local digit = tostring(i%10)
    symbols[1][i][4] = digit
end
-- VirtualKeyboard derives the unit width from the number of keys in row one.
keys[1] = {}
for i, width in ipairs({1.5, 1.05, 1.05, 1.05, 1.05, .65, .65}) do
    keys[1][i] = {label = i == 6 and "‹" or i == 7 and "›" or "", width=width}
end
table.remove(keys[3])
for i, letters in ipairs({"QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"}) do
    for j = 1, #letters do
        local c = letters:sub(j,j)
        keys[i+1][j + (i == 3 and 1 or 0)] = { c, c:lower(), label=c }
    end
end
keys[5] = {
    {label="123",width=1.4}, {label="中",width=1.3},
    { "；","，" }, {label="空格"," "," ",width=3.6},
    { "：","。" }, {label="⮠","\n","\n",width=1.7},
}
for i = 2, 5 do
    for _, k in ipairs(keys[i]) do k.width = (k.width or 1) * .7 end
end
layout.symbolmode_keys["123"] = true
layout.utf8mode_keys["中"] = true
package.loaded["ui/data/keyboardlayouts/wubi86_keyboard"] = layout

local function failure(err)
    require("logger").warn("Wubi86:", err)
    UI:show(require("ui/widget/infomessage"):new{text="五笔词库读取失败，请检查 wubi.sqlite3。"})
end

local function setLabel(key, text)
    local label = key[1][1][1]
    if label.text == text then return end
    label:free()
    label.face = key.face
    label:setText(text)
    label:setMaxWidth(key.width - 2*key.bordersize - 4)
    local size = key.face.orig_size
    while label:isTruncated() and size > 8 do
        label:free()
        size = size - 1
        label.face = Font:getFace(key.face.orig_font, size)
    end
    key.label = text
end

local function render(kb, repaint)
    local row = kb.layout[1]
    local state = kb.wubi
    setLabel(row[1], state.code)
    for i = 1, 4 do
        setLabel(row[i+1], state.words[state.offset+i] or "")
    end
    setLabel(row[6], state.offset > 0 and "‹" or "")
    setLabel(row[7], state.offset+4 < #state.words and "›" or "")
    if repaint then
        local d = row[1].dimen
        UI:setDirty(kb, "ui", require("ui/geometry"):new{x=0,y=d.y,w=kb.width,h=d.h})
    end
end

local function compose(kb, code)
    local words = {}
    if code ~= "" then
        local ok, result = pcall(dict.lookup, dict, code)
        if not ok then failure(result); return end
        if not result then return end
        words = result
    end
    kb.wubi = {code=code, words=words, offset=0}
    render(kb, true)
end

local function commit(kb, i)
    local word = kb.wubi.words[kb.wubi.offset+i]
    if word then
        compose(kb, "")
        kb.inputbox:addChars(word)
    end
end

local function bindRow(kb)
    local row = kb.layout[1]
    row[1].callback = function() compose(kb,"") end
    for i = 1, 4 do row[i+1].callback = function() commit(kb,i) end end
    for i = 6, 7 do
        row[i].callback = function()
            local state = kb.wubi
            local offset = state.offset + (i == 6 and -4 or 4)
            if offset >= 0 and offset < #state.words then
                state.offset = offset
                render(kb,true)
            end
        end
    end
    for _, k in ipairs(row) do k.skiptap = true end
    render(kb,false)
    local back = kb.layout[4][9]
    local del, hold, swipe = back.callback, back.hold_callback, back.swipe_callback
    back.callback = function()
        if kb.wubi.code == "" then return del() end
        compose(kb,kb.wubi.code:sub(1,-2))
    end
    back.hold_callback = function()
        if kb.wubi.code == "" then return hold() end
        back.ignore_key_release = true
        compose(kb,"")
    end
    back.swipe_callback = function(ges)
        if kb.wubi.code == "" then return swipe(ges) end
        compose(kb,"")
    end
end

local layouts = {"wb", "en", "de"}
local function chooser(kb)
    local dialog
    local buttons = {}
    for _, lang in ipairs(layouts) do
        table.insert(buttons, {{text=Language:getLanguageName(lang), callback=function()
            UI:close(dialog)
            kb:setKeyboardLayout(lang)
        end}})
    end
    dialog = require("ui/widget/buttondialog"):new{modal=true,title="键盘布局",buttons=buttons}
    UI:show(dialog)
end

local getLayout, setLayout = VK.getKeyboardLayout, VK.setKeyboardLayout
local addKeys, addChar = VK.addKeys, VK.addChar

local function active(kb)
    local box = kb.inputbox
    return dict and settings:readSetting(pref) and box and not box.is_password_type
        and box.text_type ~= "password" and box.input_type ~= "number"
end

function VK:getKeyboardLayout()
    if active(self) then return settings:readSetting(pref) end
    return getLayout(self)
end

function VK:setKeyboardLayout(lang)
    if not active(self) then return setLayout(self,lang) end
    local old = settings:readSetting("keyboard_layout")
    settings:saveSetting(pref,lang)
    self.wubi = nil
    self.keyboard_layer = 2
    setLayout(self,lang)
    -- Keep KOReader's original layout preference for uninstallation.
    settings:saveSetting("keyboard_layout",old)
end

function VK:addKeys()
    if not active(self) then return addKeys(self) end
    local wb = self.KEYS == keys
    if wb then
        self.wubi = self.wubi or {code="",words={},offset=0}
        if self.symbolmode then self.KEYS = symbols end
    end
    addKeys(self)
    if wb then
        self.KEYS = keys
        if not self.symbolmode then bindRow(self) end
    end
    for _, row in ipairs(self.layout) do
        for _, k in ipairs(row) do
            if self.utf8mode_keys[k.label] then
                if settings:readSetting(pref) == "en" then setLabel(k, "EN") end
                k.callback = function() self:setKeyboardLayout(wb and "en" or "wb") end
                k.hold_callback = function() chooser(self) end
                k.swipe_callback = nil
            end
        end
    end
end

function VK:addChar(c)
    if self.KEYS ~= keys or not self.wubi or self.symbolmode then return addChar(self,c) end
    if c:match("^[a-z]$") then return compose(self,self.wubi.code..c) end
    if self.wubi.code == "" then return addChar(self,c) end
    if c == " " then commit(self,1) end
end

local function enable(path)
    if not dict then
        local ok, result = pcall(Dict.open, path.."/wubi.sqlite3")
        if not ok then settings:delSetting(pref); failure(result); return end
        dict = result
    end
    VK.lang_to_keyboard_layout.wb = "wubi86_keyboard"
    Language.language_names.wb = "中文 · 五笔 86"
end

function Plugin:init()
    local saved = settings:readSetting(pref)
    if saved then
        if not require("util").arrayContains(layouts, saved) then settings:saveSetting(pref,"wb") end
        enable(self.path)
    end
    self.ui.menu:registerToMainMenu(self)
end

function Plugin:addToMainMenu(menu)
    menu.wubi86 = {
        text="五笔 86", sorting_hint="tools",
        checked_func=function() return settings:readSetting(pref) ~= nil end,
        callback=function()
            if settings:readSetting(pref) then
                settings:delSetting(pref)
                VK.lang_to_keyboard_layout.wb = nil
                Language.language_names.wb = nil
            else
                settings:saveSetting(pref,"wb")
                enable(self.path)
            end
        end,
    }
end
return Plugin
