local sqlite = require("lua-ljsqlite3/init")
local py, prefixes = {}, {}
local function loadPinyin()
    -- KOReader stores both strings and lists, including multi-syllable phrases.
    for syllable, entries in pairs(dofile("frontend/ui/data/keyboardlayouts/zh_pinyin_data.lua")) do
        if #syllable <= 6 then
            if type(entries) == "string" then entries = {entries} end
            for _, word in ipairs(entries) do
                -- Match build.py: exclude CJK planes 2 and 3 (UTF-8 F0 A0..BF).
                if word:match("^[%z\1-\127\194-\244][\128-\191]*$") and not word:match("^\240[\160-\191]") then
                    py[syllable] = py[syllable] or {}
                    table.insert(py[syllable], word)
                end
            end
            if py[syllable] then
                for i = 1, #syllable do prefixes[syllable:sub(1, i)] = true end
            end
        end
    end
end

local Dict = {}
Dict.__index = Dict
function Dict.open(file)
    if not next(py) then loadPinyin() end
    local db = sqlite.open(file, "ro")
    db:exec("PRAGMA cache_size=-512")
    local query = db:prepare("SELECT words,hints FROM codes WHERE code=?")
    return setmetatable({db=db, query=query}, Dict)
end

function Dict:lookup(code)
    if #code > 4 and not prefixes[code] then return nil end
    local words, seen = {}, {}
    local function add(word)
        if not seen[word] then
            words[#words+1] = word
            seen[word] = true
        end
    end
    local row
    if #code <= 4 then
        row = self.query:bind(code):step()
        self.query:reset()
    end
    local wildcard = code:find("z", 2)
    if row and not wildcard then
        for word in row[1]:gmatch("%S+") do add(word) end
    end
    for _, word in ipairs(py[code] or {}) do add(word) end
    if row then
        if wildcard then
            for word in row[1]:gmatch("%S+") do add(word) end
        end
        for word in row[2]:gmatch("%S+") do add(word) end
    end
    return words
end
return Dict
