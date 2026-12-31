local UI = require("ui/uimanager")
local Event = require("ui/event")
local Geom = require("ui/geometry")
local screen = require("device").screen
local out = os.getenv("OUT")
local function run()
    G_reader_settings:saveSetting("keyboard_layouts",{"en","fr","zh_CN","zh"})
    G_reader_settings:saveSetting("keyboard_layout","en")
    local plugin=assert(require("pluginloader"):getPluginInstance("wubi86"))
    local menu={}
    plugin:addToMainMenu(menu)
    if os.getenv("WUBI_RESTART") then
        assert(menu.wubi86.checked_func())
        local kb=require("ui/widget/virtualkeyboard"):new{inputbox={}}
        assert(kb.wubi and kb:getKeyboardLayout()=="wb")
        kb:free()
        print("RESTART PASS")
        return
    end
    assert(not menu.wubi86.checked_func())
    local time=require("ui/time")
    collectgarbage()
    local heap=collectgarbage("count")
    local started=time.now()
    menu.wubi86.callback()
    print("enable ms",(time.now()-started)/1000)
    collectgarbage()
    print("enable Lua heap KiB",collectgarbage("count")-heap)
    assert(menu.wubi86.checked_func())
    local VK=require("ui/widget/virtualkeyboard")
    for _, box in ipairs({{input_type="number"},{text_type="password"},{is_password_type=true}}) do
        local native=VK:new{inputbox=box}
        assert(not native.wubi and native:getKeyboardLayout()=="en")
        native:free()
    end
    local d = require("ui/widget/inputdialog"):new{title="添加笔记",input="关键词：",buttons={{{text="取消"},{text="确定"}}}}
    UI:show(d)
    d:onShowKeyboard()
    UI:forceRePaint()
    local kb=d._input_widget.keyboard
    local function shot(name)
        UI:forceRePaint()
        screen:shot(out.."/"..name..".png")
    end
    shot("start")
    print("screen",screen:getWidth(),screen:getHeight(),kb:getKeyboardLayout(),#kb.layout[1])
    assert(kb.wubi,"no wubi keyboard")
    local function key(r,c,kind,target)
        local k=(target or kb).layout[r][c]
        local a=k.dimen
        UI:sendEvent(Event:new("Gesture",{ges=kind or "tap",pos=Geom:new{x=math.floor(a.x+a.w/2),y=math.floor(a.y+a.h/2)}}))
        UI:forceRePaint()
    end
    local function typecode(str)
        for ch in str:gmatch(".") do
            local found=false
            for i,row in ipairs(kb.layout) do
                for j,k in ipairs(row) do
                    if k.key==ch then key(i,j);found=true;break end
                end
                if found then break end
            end
            assert(found,ch)
        end
    end
    local function check(text,code)
        local actual=d:getInputText()
        assert(actual=="关键词："..text, actual.." vs "..text)
        if code then assert(kb.wubi.code==code,kb.wubi.code.." vs "..code) end
    end
    typecode("wqiy")
    assert(table.concat(kb.wubi.words," ")=="你 仰泳")
    shot("font-filtered")
    key(1,1)
    typecode("khlg")
    shot("wubi")
    check("","khlg")
    typecode("w")
    check("","khlg")
    key(1,2)
    check("中国","")
    typecode("wqvb")
    key(5,4)
    check("中国你好","")
    typecode("zhong")
    typecode("guo")
    shot("pinyin")
    check("中国你好","zhong")
    key(1,7)
    assert(kb.wubi.offset==4)
    key(1,6)
    key(1,2)
    check("中国你好中","")
    typecode("ni")
    key(4,9)
    check("中国你好中","n")
    key(4,9)
    key(4,9)
    check("中国你好","")
    typecode("kwwl")
    shot("longword")
    assert(not kb.layout[1][2][1][1][1]:isTruncated(),"long candidate clipped")
    key(1,2)
    check("中国你好中华人民共和国","")
    key(5,2)
    assert(kb:getKeyboardLayout()=="en")
    typecode("abc")
    check("中国你好中华人民共和国abc")
    key(5,2)
    assert(kb:getKeyboardLayout()=="wb")
    key(5,1)
    assert(kb.symbolmode)
    key(1,1)
    key(5,1)
    assert(not kb.symbolmode)
    key(5,3)
    key(5,5)
    check("中国你好中华人民共和国abc1，。")
    typecode("w")
    key(4,9,"hold")
    key(4,9,"hold_release")
    check("中国你好中华人民共和国abc1，。","")
    typecode("hao")
    local other=assert(kb.wubi.words[2])
    key(1,3)
    check("中国你好中华人民共和国abc1，。"..other,"")
    local times={}
    for i=1,40 do
        local t=time.now()
        typecode("khlg")
        key(1,1)
        assert(kb.wubi.code=="")
        times[i]=(time.now()-t)/5000
    end
    table.sort(times)
    print("40 cycles, 5 taps/cycle ms per tap median/p95/max",times[20],times[38],times[40])
    key(5,2,"hold")
    key(5,2,"hold_release")
    shot("languages")
    local chooser=UI:getNthTopWidget()
    assert(chooser.title=="键盘布局",tostring(chooser.name).." "..tostring(chooser.title))
    assert(#chooser.buttons==3)
    for i,name in ipairs({"中文 · 五笔 86","English","Deutsch"}) do
        assert(chooser.buttons[i][1].text==name)
    end
    chooser.buttons[3][1].callback()
    UI:forceRePaint()
    assert(kb:getKeyboardLayout()=="de")
    d:setInputText("")
    UI:forceRePaint()
    kb=d._input_widget.keyboard
    local expected=""
    local function accent(r,c,ch,upper)
        if upper and not kb.shiftmode then key(4,1) end
        key(r,c,"hold")
        key(r,c,"hold_release")
        local popup=UI:getNthTopWidget()
        print("held",kb.layout[r][c].label,tostring(popup==kb))
        if ch=="ä" then shot("german-a") end
        for i,row in ipairs(popup.layout or {}) do
            for j,k in ipairs(row) do
                if k.key==ch or k.label==ch then
                    key(i,j,"tap",popup)
                    expected=expected..ch
                    print("text",d:getInputText())
                    assert(d:getInputText()==expected)
                    return
                end
            end
        end
        error("missing "..ch)
    end
    accent(3,1,"ä")
    accent(2,9,"ö")
    accent(2,7,"ü")
    accent(3,2,"ß")
    accent(3,1,"Ä",true)
    accent(2,9,"Ö",true)
    accent(2,7,"Ü",true)
    shot("german")
    key(5,2)
    assert(kb:getKeyboardLayout()=="wb")
    assert(d:getInputText()==expected)
    UI:forceRePaint()
    assert(G_reader_settings:readSetting("keyboard_layout")=="en")
    local dic=require("wubi_dict").open(plugin.path.."/wubi.sqlite3")
    assert(dic:lookup("khzg")[1]=="中国")
    assert(not dic:lookup("zhongguo"))
    for _,word in ipairs(dic:lookup("zhong")) do assert(#word<=4) end
    local samples={"k","kh","khl","khlg","wqvb","zhong","zhuang","wqiy","khzg","hao"}
    local lat={}
    collectgarbage()
    local initial=collectgarbage("count")
    for i=1,10000 do
        local t=time.now()
        assert(dic:lookup(samples[i%10+1])[1])
        lat[i]=(time.now()-t)/1000
    end
    table.sort(lat)
    print("lookup ms median/p95/max",lat[5000],lat[9500],lat[10000])
    lat=nil
    collectgarbage()
    print("Lua heap delta KiB",collectgarbage("count")-initial)
    menu.wubi86.callback()
    assert(kb:getKeyboardLayout()=="en")
    menu.wubi86.callback()
    G_reader_settings:saveSetting("wubi86_layout","zh_CN") -- Simulate an upgrade from the old picker.
    G_reader_settings:flush()
    print("PASS")
end
UI:scheduleIn(5,function()
    local ok,err=xpcall(run,debug.traceback)
    if not ok then print("FAIL",err) end
    UI:quit()
end)
