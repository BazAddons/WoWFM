"""Exercise the addon under Lua 5.1 with simulated WoW events (requires lupa)."""
from lupa.lua51 import LuaRuntime
from pathlib import Path
lua=LuaRuntime()
lua.execute("""
-- Lua 5.1's math.random uses the C library, which rolls differently on Windows
-- and Linux. A small generator of our own makes every run roll the same.
do
 local state=12345
 function math.randomseed(seed) state=math.floor(seed or 0)%2147483647 if state<=0 then state=state+2147483646 end end
 function math.random(m,n)
  state=(state*16807)%2147483647
  local r=(state-1)/2147483646
  if not m then return r end
  if not n then m,n=1,m end
  return m+math.floor(r*(n-m+1))
 end
end
app, UISpecialFrames, SlashCmdList = {}, {}, {}
local methods = {}
version=16001
function GetBuildInfo() return nil,nil,nil,version end
local pieces=0
trim={}
function methods:SetAlpha(a) self.alpha=a end
function methods:EnableMouse(value) self.mouse=value end
function methods:SetShown(value) self.visible=value end
function methods:SetVertexColor(r,g,b) self.tint={r,g,b} end
function methods:SetSize(w,h)
 assert(w>0 and h>0)
 self.width,self.height=w,h
end
function methods:GetWidth() return self.width end
function methods:SetWidth(value) self.width=value end
function methods:GetStringHeight() return 14*math.ceil(#self.text*7/self.width) end
function methods:GetUnboundedStringWidth() return #self.text*7 end
function methods:SetEnabled(value) self.enabled=value end
function methods:SetFont(_,size) self.fontSize=size end
function methods:SetFormattedText(fmt,...) self:SetText(string.format(fmt,...)) end
function methods:SetHeight(h) self.height=h end
function methods:SetPoint(...)
 self.point={...}
 if rawget(self,"isTrim") then self.anchors[self.point[1]]=self.point end
end
function methods:SetOwner(owner,anchor) self.owner=owner self.anchor=anchor end
function methods:IsOwned(owner) return self.visible==true and self.owner==owner end
function methods:GetCenter() return centerX,centerY end
function methods:SetScale(value) self.scale=value end
function methods:GetScale() return rawget(self,"scale") or 1 end
function methods:GetEffectiveScale() return rawget(self,"scale") or 1 end
function methods:IsTruncated()
 local chars=rawget(self,"maxChars")
 if chars then
  local continuation="["..string.char(128).."-"..string.char(191).."]"
  for line in self.text:gmatch("[^\\n]+") do
   if #line:gsub("́",""):gsub(continuation,"")>chars then return true end
  end
  return false
 end
 local limit=rawget(self,"fitLimit")
 return rawget(self,"clipped") or (limit and self.fontSize>limit) or false
end
function methods:SetTexture(id)
 self.texture=id
 if type(id)=='number' then pieces=pieces+1 trim[pieces]=self self.isTrim=true self.anchors={} end
 return true
end
function checkTrim()
 -- Corners and edges cut from the character select bar; compact frames
 -- also get a ninth piece, the bar's own wood as their fill.
 local mine,frames={},0
 for i=1,#trim do
  local t=trim[i]
  if t.texture==8064269 then
   frames=frames+1
   local a=t.anchors.TOPLEFT or t.anchors.BOTTOMLEFT or t.anchors.TOPRIGHT or t.anchors.BOTTOMRIGHT
   if a and a[2]==stationGuide then mine[#mine+1]=t end
  end
 end
 -- Six corner pieces (each top corner is a bracket and a short run of
 -- edge), four edges, and two more per compact frame (fill, dividers).
 -- The drawer's frame has no hangers: one piece per top corner, plus its fill.
 -- The bar also has a frame without hangers, for when it isn't at the top.
 -- Each compact frame draws both ends of the wood in full. The full radio
 -- and the station guide have 10 pieces each and the bar 2 dividers; the
 -- hanging bar 17 (6 corners, 4 edges, 6 ends, fill); the bar without
 -- hangers 16 (4 corners, 2 edges, 4 ends, 2 rows of 3 tiles); the drawer
 -- 4 corners, 2 edges, 4 ends and 32 rows of 3 tiles.
 local rows=math.ceil((454-72)/12)
 assert(frames==10+10+2+17+16+(10+rows*3) and #mine==10)
 local tl,br,top
 for _,t in ipairs(mine) do
  local a,b=t.anchors.TOPLEFT,t.anchors.BOTTOMRIGHT
  if a and not b and a[3]=="TOPLEFT" and a[4]<0 then tl=t end
  if b and not a and b[3]=="BOTTOMRIGHT" then br=t end
  if a and b and a[3]=="TOPLEFT" and b[3]=="TOPRIGHT" then top=t end
 end
 -- Corners hang by their own corner, just outside the frame.
 assert(tl and tl.anchors.TOPLEFT[5]>0)
 assert(br and br.anchors.BOTTOMRIGHT[4]>0)
 -- The top edge stretches from one point of the frame to another.
 assert(top)
end
local function widget()
    return setmetatable({scripts={},clock=0}, {__index=function(_,k) return methods[k] or function() end end})
end
displays={}
powerButtons={}
function methods:RegisterForClicks(left,right)
 if right=="RightButtonUp" and (self.width==46 or self.width==40) and self.width==self.height and self~=WoWFMCompactStation then
  table.insert(powerButtons,self)
 end
 if right=="RightButtonUp" and (self.width==240 or self.width==276) then table.insert(displays,self) end
end
function methods:SetClampedToScreen(value) self.clamped=value end
function methods:SetScript(k,f)
 self.scripts[k]=f
 if captureDrag and k=="OnUpdate" then dragDriver=self end
end
-- Like the game: a hook runs after whatever handler is there, now or later set.
function methods:HookScript(k,f)
 local old=self.scripts[k]
 self.scripts[k]=old and function(...) old(...) f(...) end or f
end
function methods:GetScript(k) return self.scripts[k] end
function methods:Show()
 local old=self.visible
 self.visible=true
 if old~=true and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function methods:Hide()
 local old=self.visible
 self.visible=false
 if old==true and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:GetText() return self.text end
function methods:ClearFocus() self.focus=false end
function methods:SetFocus() self.focus=true end
function methods:SetText(value)
 self.text=value self.lines={}
 if value=="Mix" and self.width==45 then mixButton=self end
 if value=="Station Guide" and self.width==202 then guideHeading=self end
 if value=="Play mix" and self.width==98 then playMix=self end
 if value=="None" and self.width==58 then mixAll=self end
 if value=="Mix queue" and self.width==108 then queueButton=self end
 if value=="Find" and self.width==48 then findButton=self end
 if value=="Stories" and self.width==64 then storiesButton=self end
end
function methods:AddLine(value) table.insert(self.lines,value) end
function methods:IsShown() return self.visible end
function methods:SetFrameStrata(value) self.strata=value end
function methods:GetFrameStrata() return rawget(self,"strata") or "MEDIUM" end
function methods:SetFrameLevel(value) self.frameLevel=value end
function methods:GetFrameLevel() return rawget(self,"frameLevel") or 1 end
function methods:RegisterEvent(e) if e=='PLAYER_LOGIN' then login=self end end
local faceArt={}
studioBars={}
function SetPortraitTextureFromCreatureDisplayID(_,id) lastPortrait=id end
faceText={}
miniLabels={}
chapterTicks={}
function methods:CreateTexture(_,layer,_,sublevel)
 local texture=widget()
 if self==WoWFMStudio and layer=="ARTWORK" then table.insert(studioBars,texture) end
 if layer=="OVERLAY" and sublevel==2 then
  table.insert(chapterTicks,texture)
  return texture
 end
 if self==WoWFMCompact and layer=='ARTWORK' then miniRail=texture end
 if self==WoWFMCompact and layer=='OVERLAY' then miniFill=texture end
 if self==WoWFMClassic and layer=='ARTWORK' then table.insert(faceArt,texture) end
 if layer=="BACKGROUND" and (self==WoWFMClassic or self==WoWFMCompact) then self.face=texture end
 return texture
end
function methods:CreateFontString()
 local t=widget()
 if self==findBox then self.hint=t end
 if self==WoWFMCompact then table.insert(miniLabels,t) end
 if self==WoWFMClassic then table.insert(faceText,t) end
 return t
end
function checkDial(band,x,powered)
 local count,marks,needle,strip=0,0,false,false
 for _,t in ipairs(faceText) do
  if type(t.point)=='table' and t.point[5]==-80.5 then
   assert(t.visible==(band=='AM'))
   assert(tonumber(t.text)==500+250*count)
   count=count+1
  end
 end
 for _,t in ipairs(faceArt) do
  if t.width==278 and t.height==13 then
   strip=true
   assert(t.visible==(band=='AM'))
  elseif t.width==3 and t.height==2 and t.visible then
   assert(t.point[4]>=128 and t.point[4]<=384)
   marks=marks+1
  elseif t.width==2 and t.height==14 then
   needle=true
   assert(t.visible==powered and math.abs(t.point[4]-x)<.001)
  end
 end
 assert(needle and strip and count==6 and marks==(band=='AM' and 1 or 7)-(powered and 1 or 0))
end
methods.GetNormalTexture=widget
Minimap,UIParent,GameTooltip=widget(),widget(),widget()
Minimap:SetSize(140,140) -- BazLib's launcher places its button by the minimap's size
-- The minimap button is BazLib's launcher; its live tooltip runs on a ticker.
function hoverTick()
 local ticker=app.launcher.ticker
 if ticker:IsShown() then ticker.scripts.OnUpdate(ticker,.3) end
end
UIParent:SetSize(1280,720)
centerX,centerY=640,360
SOUNDKIT={IG_MAINMENU_OPTION_CHECKBOX_ON=856}
function PlaySound(id) assert(id==856 or id==852) end
-- Blizzard's tab helpers, for the studio drawer's Now Playing and Stations tabs.
function PanelTemplates_TabResize(tab) end
function PanelTemplates_SelectTab(tab) tab.selected=true end
function PanelTemplates_DeselectTab(tab) tab.selected=false end
function methods:GetBottom() return 300 end
function methods:GetHeight() return self.height end
guideRows,programRows,nav={},{},{}
-- Frames know their parent, as in the game.
function methods:GetParent() return rawget(self,"parentFrame") end
function methods:SetParent(parent) self.parentFrame=parent end
function CreateFrame(kind,name,parent,template)
 local f=widget()
 f.parentFrame=parent
 if name=="WoWFMVolume" or name=="WoWFMStudioVolume" then
  if name=="WoWFMVolume" then volumeBar=parent end
  assert(kind=="Slider")
  function f:SetValue(v)
   self.percent=v
   if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end
  end
 end
 if kind=="EditBox" and template=="InputBoxTemplate" then findBox=f end
 if parent==WoWFMPanel and template=="BackdropTemplate" then stationGuide=f end
 if stationGuide and parent==stationGuide and kind=="Frame" then library=f end
 if stationGuide and parent==stationGuide and template=="UIPanelButtonTemplate" and not back then back=f end
 if library and parent==library then
  table.insert(template and nav or programRows,f)
 end
 if stationGuide and parent==stationGuide and kind=="Button" and not template then
  table.insert(guideRows,f)
 end
 if template=='MaximizeMinimizeButtonFrameTemplate' then
  f.MinimizeButton,f.MaximizeButton=widget(),widget()
  compactControl=f.MinimizeButton
 end
 if name then _G[name]=f end
 return f
end
C_Timer={After=function(_,fn) fn() end,NewTimer=function(seconds,fn)
 timer={seconds=seconds,Cancel=function(self) self.canceled=true end,callback=fn}
 return timer
end}
function PlaySoundFile(path) return path~='bad',42 end
levels={Sound_MasterVolume="0.72",Sound_EnableMusic="0",Sound_MusicVolume="0.34"}
changes=0
C_CVar={
 GetCVar=function(k) return levels[k] end,
 SetCVar=function(k,v)
  assert(levels[k] and k~='Sound_MasterVolume' and v>=0 and v<=1)
  changes=changes+1
  levels[k]=tostring(v)

 end
}
function StopSound(handle) assert(handle==42) end
uptime=100
function GetTime() return uptime end
function IsShiftKeyDown() return shiftDown end
function IsControlKeyDown() return ctrlDown end
""")
for file in Path('WoWFM/WoWFM.toc').read_text('utf8').splitlines():
    if file.endswith('.lua'):
        lua.execute((Path('WoWFM')/file.replace('\\','/')).read_text('utf8'),'WoWFM',lua.globals().app)
from packs import register
register(lua)
lua.execute("app.collectStations(); app.buildReels(); app.startRadio(); app.startPanel(); login=app.loginButton")
lua.execute("""
checkTrim()
assert(WoWFMDB==nil and SLASH_WOWFM1=="/wowfm")
version=16001
login.scripts.OnEvent()
assert(app.db==WoWFMDB and app.db.seen and app.db.station==1)
-- The first time, the studio look shows the bar with its drawer slid open.
assert(WoWFMCompact:IsShown() and not WoWFMPanel:IsShown() and not app.on)
local cmd=SlashCmdList.WOWFM
assert(WoWFMDrawer:IsShown() and WoWFMDrawer.height==454 and WoWFMStudio.width==453)
assert(WoWFMCompact:GetFrameStrata()=="LOW" and WoWFMDrawer:GetFrameStrata()=="LOW")
assert(WoWFMCompact:GetFrameLevel()>WoWFMDrawer:GetFrameLevel()+1)
assert(WoWFMPanel:GetFrameStrata()=="DIALOG")
cmd("classic")
assert(not WoWFMDrawer:IsShown() and not WoWFMCompact:IsShown() and WoWFMPanel:IsShown() and WoWFMPanel.width==512)
local shuffle=app.settings._optionsTables["WoWFM-play"].func().args.noShuffle
assert(shuffle.get())
shuffle.set(nil,false)
assert(app.db.noShuffle)
cmd("recent")
assert(#app.recentPrograms()==0 and not programRows[1]:IsShown() and nav[3].text=="Refresh")
stationGuide:Hide()
local breaks=app.settings._optionsTables["WoWFM-play"].func().args.breakRate
assert(breaks.get()=='three')
breaks.set(nil,'off')
cmd('guide')
assert(#guideRows==8 and stationGuide:IsShown())
assert(stationGuide.point[1]=="TOP" and stationGuide.height==220)
assert(guideRows[8].point[3]==-166 and guideRows[8].height==40)
local function layout(x,y,anchor,height)
 centerX,centerY=x,y
 stationGuide.scripts.OnEvent()
 assert(stationGuide.point[1]==anchor and stationGuide.height==height)
end
layout(640,150,"BOTTOM",288)
layout(640,550,"TOP",288)
layout(1000,360,"RIGHT",288)
guideRows[1].scripts.OnEnter()
assert(app.stationTip.point[1]=="BOTTOMRIGHT")
guideRows[1].scripts.OnLeave()
layout(280,360,"LEFT",288)
guideRows[1].program.maxChars=#app.preview(1).title
stationGuide.Refresh()
assert(guideRows[1].program.text==app.preview(1).title)
guideRows[1].program.maxChars=nil
UIParent:SetSize(900,600)
layout(450,300,"CENTER",288)
UIParent:SetSize(1280,720)
layout(640,360,"TOP",220)
stationGuide.Refresh()
for i,row in ipairs(guideRows) do
 local track,version=app.preview(i)
 assert(row.program.text=='Next • '..(track.episode or track.title))
 row.scripts.OnEnter()
 assert(app.stationTip.labels[4].text==track.title and version==track)
 local tip=app.stationTip
 assert(tip.headerRule:IsShown() and tip.footerRule:IsShown())
 assert(tip.spine.point[4]>tip.logo.width and tip.spine.point[4]<tip.labels[1].point[4])
 assert(tip.headerRule.point[5]>tip.labels[3].point[5] and tip.footerRule.point[5]>tip.labels[tip.count].point[5])
 assert(tip.headerRule.width==tip.footerRule.width and tip.headerRule.width>0)
 assert(tip.logo.texture==app.stations[i].logo and tip.logo.point[1]=="LEFT")
 assert(tip.logo.height==tip.logo.width and tip.labels[1].point[4]>tip.logo.width+tip.logo.point[4])
 assert(tip.labels[1].point[4]==tip.labels[tip.count].point[4] and tip.height>=tip.logo.height+22)
 row.scripts.OnLeave()
end
assert(not app.db.lastPlayed and not app.db.cleanNext and not app.on)
guideRows[1].scripts.OnEnter()
assert(app.stationTip.labels[3].text:find("DJ intro"))
cmd('dj off')
assert(not app.stationTip.labels[3].text:find("DJ intro"))
cmd('dj auto')
assert(app.stationTip.labels[3].text:find("DJ intro"))
stationGuide:Hide()
-- Back-announces come at random after talk songs; most checks expect the
-- next program, so the helper steps past them unless keepBacks is set.
local keepBacks
local function finishProgram()
 if app.track.follow then
  local link,linkTimer=app.track,timer
  assert(timer.seconds==link.intro and link.seconds==link.intro+link.follow.seconds)
  timer.callback()
  assert(app.track==link.follow and timer.seconds==link.follow.seconds)
  local songTimer=timer
  linkTimer.callback()
  assert(timer==songTimer and not songTimer.canceled)
 end
 timer.callback()
 if not keepBacks and app.track and app.track.title:find("^Back%-announce") then timer.callback() end
end
-- The fixed alternation below predates mixed talk; check talk separately.
local stashed={}
for _,station in ipairs(app.stations) do
 for _,track in ipairs(station.tracks) do
  if track.lines then stashed[track]={track.lines,track.backs} track.lines=nil track.backs=nil end
 end
end
for id,station in ipairs(app.stations) do
 if #station.tracks>0 then
  cmd(tostring(id))
  for _,track in ipairs(station.tracks) do
   assert(app.track==track and track.seconds>0 and track.title and track.path)
   timer.callback()
  end
  for _,track in ipairs(station.tracks) do
   assert(app.track==(track.clean or track) and timer.seconds==app.track.seconds)
   assert(app.track.title==track.title)
   timer.callback()
  end
  for _,track in ipairs(station.tracks) do
   assert(app.track==(track.alternate or track))
   finishProgram()
  end
  for _,track in ipairs(station.tracks) do
   assert(app.track==(track.clean or track))
   finishProgram()
  end
  assert(app.track==station.tracks[1])
  cmd('power')
  assert(timer.canceled and not app.track)
 end
end
for track,talk in pairs(stashed) do track.lines,track.backs=talk[1],talk[2] end
-- Blackrock mixes talk: spoken lines hand off to the uncut record, chatter
-- and ads join the breaks, and DJ off never plays a line.
do
 local station=app.stations[2]
 assert(next(stashed) and #app.talk[2].chatter>0 and #app.talk[2].ads>0)
 local inBreaks={}
 for _,spot in ipairs(station.breaks) do inBreaks[spot]=true end
 for _,spot in ipairs(app.talk[2].chatter) do assert(inBreaks[spot] and spot.isBreak) end
 -- Back-announces name the song that just ended and are never breaks.
 local backOf={}
 for _,track in ipairs(station.tracks) do
  for _,back in ipairs(track.backs or {}) do
   assert(back.path and back.title:find(track.title,1,true) and not inBreaks[back])
   backOf[back]=track.title
  end
 end
 assert(next(backOf))
 local lastSong,backs=nil,0
 local lineSeen={}
 for _,track in ipairs(station.tracks) do
  if track.lines then for _,line in ipairs(track.lines) do lineSeen[line]=false end end
 end
 cmd('2')
 keepBacks=true
 local heard=0
 for _=1,4*#station.tracks do
  if backOf[app.track] then
   assert(backOf[app.track]==lastSong)
   backs=backs+1
   timer.callback()
  elseif app.track.isBreak then lastSong=nil timer.callback()
  else
   lastSong=app.track.title
   -- Only the host introduces talk songs; older guest intros are retired.
   for _,t in ipairs(station.tracks) do
    if t.lines and t.title==app.track.title then
     assert(app.track~=t.alternate and (not t.clean or app.track~=t))
    end
   end
   if lineSeen[app.track]~=nil then
    lineSeen[app.track]=true heard=heard+1
    assert(app.track.follow and app.track.follow.path)
   end
   finishProgram()
  end
 end
 keepBacks=nil
 assert(heard>0 and backs>0)
 cmd('dj off')
 for n=1,2*#station.tracks do
  -- The program already on air when DJ goes off may still be a line.
  assert(n==1 or (app.track.isBreak and not backOf[app.track]) or lineSeen[app.track]==nil)
  if app.track.isBreak then timer.callback() else finishProgram() end
 end
 cmd('dj auto')
 cmd('power')
end
cmd('1')
local old=timer
local saved=app.track
local skin=app.settings._optionsTables["WoWFM-display"].func().args.skin
-- Two looks are left; the setting offers only those.
local looks={}
for k in pairs(skin.values) do looks[#looks+1]=k end
table.sort(looks)
assert(table.concat(looks,",")=="auto,forever")
for _,style in ipairs({"forever","auto"}) do
 skin.set(nil,style)
 assert(app.db.skin==style and skin.get()==style and timer==old and app.track==saved and not old.canceled)
 -- The full radio shows its frame; the bar shows one of its two (not
 -- hanging here, so the one without hangers).
 local shown={}
 for i=1,#trim do
  local t=trim[i]
  if t.texture==8064269 and t.visible~=false then
   for _,a in pairs(t.anchors) do shown[a[2]]=(shown[a[2]] or 0)+1 break end
  end
 end
 assert((shown[WoWFMClassic] or 0)==10)
 -- plus its two dividers
 -- (4 corners, 2 edges, 4 ends and 6 tiles of wood)
 assert((shown[WoWFMCompact] or 0)==16+2)
 assert(WoWFMClassic.face.texture:find("Forever.tga"))
end
-- Dragging the bar leaves its clock running.
do
 local clock=WoWFMCompact.scripts.OnUpdate
 assert(clock)
 WoWFMCompact.scripts.OnDragStart(WoWFMCompact)
 WoWFMCompact.scripts.OnDragStop(WoWFMCompact)
 assert(WoWFMCompact.scripts.OnUpdate==clock)
end
-- A finish saved before they were removed reads as the Forever radio.
app.db.skin="cherry"
assert(skin.get()=="forever")
skin.set(nil,"auto")
cmd("classic")
cmd('dj off')
assert(timer==old and app.track==saved)
cmd('next')
local current=timer
assert(old.canceled and current~=old and app.track==app.stations[1].tracks[3].clean)
old.callback()
assert(timer==current and not timer.canceled)
cmd('dj always')
assert(#displays==2)
for _,display in ipairs(displays) do
 display.scripts.OnEnter(display)
 display.scripts.OnClick(display,'RightButton')
 local item=app.recentPrograms()[1].item
 assert(current.canceled and (app.track.intro or (not item.clean and item==app.track and not item.isBreak)))
 current=timer
end
cmd('dj auto')
cmd('4')
local talk=timer
current.callback()
assert(timer==talk and not talk.canceled)
assert(app.track.title=='The Auction House Report - Four Gold')
assert(app.track.episode=='Four Gold')
cmd('guide')
local report=guideRows[4]
assert(report.program.text=='Now • Four Gold')
assert(report.genre.text=='The Auction House Report')
report.genre.maxChars=16
stationGuide.Refresh()
assert(report.genre.text=="Auction Report")
report.genre.maxChars=nil
report.genre.clipped=true
stationGuide.Refresh()
assert(report.genre.text=="Talk radio" and report.program.text=="Now • Four Gold")
report.genre.clipped=false
report.scripts.OnEnter()
assert(app.stationTip.labels[4].text==app.track.title and app.stationTip.labels[6].text==app.preview(4).title)
assert(timer==talk and not talk.canceled)
cmd('next')
local nextEpisode=app.stations[4].tracks[3] or app.stations[4].tracks[1]
assert(talk.canceled and timer~=talk and app.track==nextEpisode)
assert(app.stationTip.labels[4].text==nextEpisode.title and report.program.text=='Now • '..nextEpisode.episode)
local _,therapy=app.preview(4)
assert(therapy.episode=='Let the Mage Finish' and app.stationTip.labels[6].text==therapy.title)
timer.callback()
assert(app.track==therapy and report.program.text=='Now • Let the Mage Finish')
stationGuide:Hide()
assert(not app.stationTip:IsShown())
local therapyTimer=timer
talk.callback()
assert(app.track==therapy and timer==therapyTimer and not therapyTimer.canceled)
local _,lake=app.preview(4)
assert(lake.title=='Goldshire After Dark - A Real Lake')
therapyTimer.callback()
assert(app.track==lake and not app.track.isBreak)
local _,afterLake=app.preview(4)
assert(afterLake.episode=='Two Short Flashes')
timer.callback()
assert(app.track==afterLake and afterLake~=lake)
cmd('3')
local songs=app.stations[3].tracks
app.stations[3].tracks={app.track}
local single=timer
cmd('next')
assert(timer==single and not single.canceled)
app.stations[3].tracks=songs
cmd('power')
talk.callback()
assert(not app.track and not app.on)
login.scripts.OnEvent()
cmd('1')
-- Booty Bay has spoken lines now, so the song can come back as any of its
-- versions; which one depends on the random roll.
assert(app.track and app.track.title==app.stations[1].tracks[6].title and not app.track.isBreak)
cmd('power')
cmd('guide')
compactControl.scripts.OnClick()
assert(WoWFMCompact:IsShown() and not WoWFMPanel:IsShown())
cmd('8')
app.step(1)
assert(app.db.station==1 and app.on)
local previousTimer=app.track and timer
local savedEight=app.stations[8].tracks
app.stations[8].tracks={}
cmd('8')
assert(not app.track and (not previousTimer or previousTimer.canceled))
cmd('guide')
assert(guideRows[8].program.text=='Off air')
app.stations[8].tracks=savedEight
local predicted,versionToPlay=app.preview(2)
guideRows[2].scripts.OnClick()
-- Blackrock may open a song with a random spoken line instead of the previewed version.
assert(not stationGuide:IsShown() and (app.track==versionToPlay or predicted.lines) and app.track.title==predicted.title)
cmd('guide')
local _,following=app.preview(2)
finishProgram()
assert((app.track==following or app.track.title==following.title) and guideRows[2].program.text=='Now • '..following.title)
stationGuide:Hide()
app.stations[9]={id='Missing',seed=9,name='Missing',dial='90 FM',tracks={{title='Fallback',path='bad',seconds=2}}}
cmd('9')
assert(app.problem)
app.stations[9].tracks[1].clean={path='good',seconds=8}
cmd('9')
assert(not app.problem and app.track.path=='good' and timer.seconds==8)
app.stations[10]={id='Test',seed=10,name='Test',dial='91 FM',tracks={{path='a',title='A',seconds=5},{path='b',title='B',seconds=4}}}
cmd('10')
assert(app.track.title=='A')
timer.callback()
assert(app.track.title=='B')
cmd('power')
assert(timer.canceled and not app.on and not app.track)
breaks.set(nil,'three')
-- One clip per break in deck order; the break clock is checked below.
cmd('dj off')
for id=1,8 do
 local spots=app.stations[id].breaks
 assert(#spots>=1)
 cmd(tostring(id))
 cmd('next')
 for turn=1,#spots+1 do
  local pick=(turn-1)%#spots+1
  -- The skip above already counted as the first program.
  if turn>1 then finishProgram() end
  finishProgram()
  assert(app.upcomingBreak(id)==spots[pick])
  local before=app.db.lastPlayed[id]
  local _,expected=app.preview(id)
  finishProgram()
  assert(app.track==spots[pick] and app.track.isBreak and app.db.lastPlayed[id]==before)
  assert(not app.upcomingBreak(id))
  local oldSpot=timer
  if turn%2==0 then timer.callback() else cmd('next') end
  oldSpot.callback()
  assert((app.track==expected or app.stations[id].tracks[1].lines and app.track.title==expected.title) and timer~=oldSpot)
 end
 cmd('power')
end
cmd('dj auto')
-- The break clock: an ID or ad always hands off to booth talk, and a booth
-- break sometimes opens with an ID or ad. A fixed roll forces each case.
do
 local station=app.stations[2]
 local opener,booth
 for i,spot in ipairs(station.breaks) do
  if spot.opener and not opener then opener=i end
  if spot.booth and not booth then booth=i end
 end
 assert(opener and booth and #station.openers>0)
 local function toBreak()
  for _=1,8 do
   if app.track.isBreak and not app.track.title:find("^Back%-announce") then return end
   finishProgram()
  end
  error("no break")
 end
 local roll=math.random
 local function fixed(five)
  math.random=function(a,b)
   if a==5 and not b then return five end
   if b then return roll(a,b) elseif a then return roll(a) end
   return roll()
  end
 end
 fixed(2)
 app.db.lastBreak[2]=opener-1
 cmd('2')
 toBreak()
 assert(app.track==station.breaks[opener])
 timer.callback()
 assert(app.track.booth and app.track.isBreak)
 timer.callback()
 assert(not app.track.isBreak)
 cmd('power')
 fixed(1)
 app.db.lastBreak[2]=booth-1
 cmd('2')
 toBreak()
 assert(app.track.opener)
 timer.callback()
 assert(app.track==station.breaks[booth])
 timer.callback()
 assert(not app.track.isBreak)
 cmd('power')
 -- DJ off never pairs: an opener goes straight back to music.
 cmd('dj off')
 app.db.lastBreak[2]=opener-1
 cmd('2')
 toBreak()
 assert(app.track==station.breaks[opener])
 timer.callback()
 assert(not app.track.isBreak)
 cmd('power')
 cmd('dj auto')
 math.random=roll
end
app.stations[10].breaks={{isBreak=true,path='bad',title='Broken spot',seconds=3}}
cmd('10')
for _=1,3 do timer.callback() end
assert(not app.problem and app.track and not app.track.isBreak)
cmd('power')
-- Skipping songs still reaches the breaks, where the talk lives.
do
 cmd('2')
 local reached
 for _=1,3 do
  cmd('next')
  if app.track.isBreak then reached=true break end
 end
 assert(reached)
end
breaks.set(nil,'off')
cmd('dj always')
app.db.lastPlayed[1]=nil
local first=app.stations[1].tracks[1]
-- These checks are about the record's own intro, so set its spoken lines and back-announces aside.
local firstLines,firstBacks=first.lines,first.backs
first.lines,first.backs=nil,nil
app.db.altNext[first.path]=true
cmd('1')
local interrupted=timer
assert(app.track.follow)
cmd('2')
local other=timer
interrupted.callback()
assert(interrupted.canceled and timer==other and not other.canceled)
app.db.lastPlayed[1]=nil
app.db.altNext[first.path]=true
local savedPath=first.alternate.path
first.alternate.path='bad'
cmd('1')
assert(app.track==first)
first.alternate.path=savedPath
first.lines,first.backs=firstLines,firstBacks
cmd('power')
app.db.lastPlayed[1]=nil
app.db.altNext[first.path]=true
cmd('1')
local songPath=first.clean.path
first.clean.path='bad'
timer.callback()
assert(app.track and app.track.title~=first.title and not app.problem)
first.clean.path=songPath
cmd('power')

local actualEpisodes=app.stations[4].tracks
app.db.lastPlayed[4]=nil
cmd('shows')
assert(programRows[8]:IsShown() and programRows[8].item==actualEpisodes[8])
assert(programRows[8].title.text=='Five Minutes of Quiet')
programRows[8].scripts.OnClick()
assert(app.track==actualEpisodes[8])
cmd('shows')
assert(nav[2]:IsShown())
nav[2].scripts.OnClick()
assert(programRows[1].index==9 and programRows[1].title.text=='Everything Else')
programRows[1].scripts.OnClick()
assert(app.track==actualEpisodes[9])
local ninth=timer
cmd('shows 0')
assert(timer==ninth and not ninth.canceled)
cmd('shows 9')
assert(ninth.canceled and app.track==actualEpisodes[9] and app.db.station==4)
cmd('shows')
assert(nav[1]:IsShown() and programRows[1].item==actualEpisodes[9])
assert(programRows[2].item==actualEpisodes[10] and programRows[2].title.text=="In Big Letters")
cmd('shows 10')
assert(app.track==actualEpisodes[10] and app.db.station==4)
local tenth=timer
cmd('shows '..(#actualEpisodes+1))
assert(timer==tenth and not tenth.canceled)
assert(programRows[3].item==actualEpisodes[11] and programRows[3].title.text=="Nobody Look")
cmd('shows 11')
assert(tenth.canceled and app.track==actualEpisodes[11])
assert(programRows[4].item==actualEpisodes[12] and programRows[4].title.text=="Standing Room Only")
cmd('shows 12')
assert(app.track==actualEpisodes[12] and app.db.station==4)
assert(programRows[5].item==actualEpisodes[13] and programRows[5].title.text=="On Account")
cmd('shows 13')
assert(app.track==actualEpisodes[13] and app.db.station==4)
assert(programRows[6].item==actualEpisodes[14] and programRows[6].title.text=="One More Pass")
cmd('shows 14')
assert(app.track==actualEpisodes[14] and app.db.station==4)
assert(programRows[7].item==actualEpisodes[15] and programRows[7].title.text=="Proof of Hoof")
cmd('shows 15')
assert(app.track==actualEpisodes[15] and app.db.station==4)
assert(programRows[8].item==actualEpisodes[16] and programRows[8].title.text=="The Sound of Money")
cmd('shows 16')
assert(app.track==actualEpisodes[16] and app.db.station==4)
cmd('shows')
nav[2].scripts.OnClick()
assert(programRows[1].item==actualEpisodes[17] and programRows[1].title.text=="One More Page")
assert(programRows[2].item==actualEpisodes[18] and programRows[2].title.text=="Get It in Writing")
assert(programRows[3].item==actualEpisodes[19] and programRows[3].title.text=="Slight Wear")
assert(programRows[4].item==actualEpisodes[20] and programRows[4].title.text=="Two Left Feet")
assert(programRows[5].item==actualEpisodes[21] and programRows[5].title.text=="While You Were Drinking")
assert(programRows[6].item==actualEpisodes[22] and programRows[6].title.text=="Return Fare")
assert(programRows[7].item==actualEpisodes[23] and programRows[7].title.text=="Valued Customers")
assert(programRows[8].item==actualEpisodes[24] and programRows[8].title.text=="Two Copper")
programRows[1].scripts.OnClick()
assert(app.track==actualEpisodes[17] and app.db.station==4)
stationGuide:Hide()
cmd('power')
app.db.lastPlayed[4]=nil
local episodes={}
for i=1,7 do episodes[i]=actualEpisodes[i] end
app.stations[4].tracks=episodes
cmd('1')
local beforeBrowse=timer
cmd('shows')
assert(library:IsShown() and not guideRows[4]:IsShown() and back.text=="Back")
assert(programRows[7].item==episodes[7] and programRows[7].title.text=="Two Feet Off the Floor")
assert(programRows[7].detail.text=="Looking for Group Therapy" and programRows[7].time.text=="1:44")
assert(not programRows[8]:IsShown() and not nav[2]:IsShown())
programRows[7].scripts.OnEnter()
assert(GameTooltip.text==episodes[7].title and timer==beforeBrowse and not timer.canceled)
back.scripts.OnClick()
assert(not library:IsShown() and guideRows[4]:IsShown() and not GameTooltip:IsShown())
guideRows[4].scripts.OnClick(nil,'RightButton')
programRows[7].scripts.OnClick()
assert(app.track==episodes[7] and beforeBrowse.canceled and not stationGuide:IsShown())
local picked=timer
cmd('shows')
programRows[7].scripts.OnClick()
assert(picked.canceled and app.track==episodes[7] and timer~=picked)
picked.callback()
assert(app.track==episodes[7])
timer.callback()
assert(app.track==episodes[1])
for i=8,10 do episodes[i]={title='New - Test '..i,episode='Test '..i,seconds=60,path='test'..i} end
cmd('shows')
assert(nav[2]:IsShown() and not nav[1]:IsShown())
nav[2].scripts.OnClick()
assert(programRows[2].index==10 and not programRows[3]:IsShown() and nav[1]:IsShown())
nav[1].scripts.OnClick()
assert(programRows[1].item==episodes[1])
nav[2].scripts.OnClick()
programRows[2].scripts.OnClick()
cmd('shows')
assert(app.track==episodes[10] and programRows[2].item==app.track)
cmd('4')
local waiting=timer
cmd('guide')
guideRows[2].scripts.OnClick(nil,'RightButton')
assert(timer==waiting and not timer.canceled)
do
 local selected=programRows[2].item
 programRows[2].scripts.OnClick()
 assert(waiting.canceled and app.db.station==2 and app.track.title==selected.title)
end
episodes[10].path='bad'
app.tune(4,true,10)
assert(app.problem and not app.track and app.db.station==4)
app.stations[4].tracks=actualEpisodes
cmd('power')

local order=app.settings._optionsTables["WoWFM-play"].func().args.frequencyOrder
assert(not order.get())
cmd('4')
local active=timer
order.set(nil,true)
assert(timer==active and not timer.canceled)
checkDial('AM',299.4176,true)
cmd('power')
checkDial('AM',299.4176,false)
for _,id in ipairs({5,6,3,1,8,2,7,4}) do
 WoWFMPanel.scripts.OnMouseWheel(WoWFMPanel,1)
 assert(app.db.station==id)
 local s=app.stations[id]
 checkDial(s.band,id==4 and 299.4176 or 128+12.8*(s.frequency-88),true)
end
for _,id in ipairs({7,2,8,1,3,6,5,4}) do
 WoWFMCompact.scripts.OnMouseWheel(WoWFMCompact,-1)
 assert(app.db.station==id)
end
order.set(nil,false)
app.step(-1)
assert(app.db.station==3)
cmd('power')

-- Browsing station breaks is passive, including from a second program page.
do
 local swap=nav[3]
 breaks.set(nil,'off')
 cmd('shows 10')
 local original=timer
 cmd('shows')
 assert(nav[1]:IsShown() and swap.text=='Breaks')
 swap.scripts.OnClick()
 assert(swap.text=='Shows' and not nav[1]:IsShown())
 assert(programRows[3].title.text=='The Other End' and programRows[3].detail.text=='The Ledger')
 assert(programRows[3].time.text=='0:31' and programRows[5].title.text=='The Other Towel')
 for n,row in ipairs(programRows) do assert(row:IsShown()==(n<=#app.stations[4].breaks)) end
 programRows[2].scripts.OnClick(nil,"RightButton")
 assert(programRows[1].index==2 and not swap:IsShown())
 back.scripts.OnClick()
 assert(swap.text=="Shows" and programRows[2].item==app.stations[4].breaks[2])
 swap.scripts.OnClick()
 assert(nav[1]:IsShown() and programRows[2].item==actualEpisodes[10])
 shiftDown=true
 programRows[2].scripts.OnClick(nil,"RightButton")
 shiftDown=nil
 assert(programRows[1].index==2 and programRows[2].index==3 and programRows[3].index==13)
 assert(programRows[3].detail.text=="Chapter 2 of 4" and not programRows[4]:IsShown())
 programRows[3].scripts.OnClick(nil,"RightButton")
 assert(programRows[2].item==actualEpisodes[10] and programRows[2].detail.text=="Match • 1337 AM")
 back.scripts.OnClick()
 assert(programRows[3].index==13)
 back.scripts.OnClick()
 assert(nav[1]:IsShown() and programRows[2].item==actualEpisodes[10] and original==timer)
 cmd('breaks')
 programRows[3].scripts.OnEnter()
 assert(GameTooltip.lines[1]:find('Play once') and timer==original and not original.canceled)
 local last=app.db.lastBreak[4]
 programRows[3].scripts.OnClick()
 assert(original.canceled and app.track==app.stations[4].breaks[3] and not stationGuide:IsShown())
 original.callback()
 assert(app.track.isBreak and app.db.lastBreak[4]==last and app.db.noBreaks)
 finishProgram()
 assert(app.track==actualEpisodes[11])
 cmd("shows "..#actualEpisodes)
 finishProgram()
 assert(app.track==actualEpisodes[1])
 cmd('mix')
 local mixTimer=timer
 cmd('breaks 5')
 assert(app.mix and timer==mixTimer and swap.text=='Songs')
 cmd('breaks 5 2')
 assert(not app.mix and mixTimer.canceled and app.track.title=='Dedications • Two Hinges')
 cmd('next')
 assert(app.db.station==5 and not app.track.isBreak)
 cmd('4')
 local pending=timer
 cmd('breaks 5 0')
 cmd('breaks 7 bad')
 cmd('breaks 99')
 cmd('breaks 1')
 local playNormally=PlaySoundFile
 function PlaySoundFile() return false end
 programRows[2].scripts.OnClick()
 assert(stationGuide:IsShown() and timer==pending and not pending.canceled)
 PlaySoundFile=playNormally
 cmd('breaks 4 3')
 pending.callback()
 assert(pending.canceled and app.track==app.stations[4].breaks[3])
 for id=1,8 do
  local station=app.stations[id]
  for n,clip in ipairs(station.breaks) do
   local before=timer
   local upcoming=app.preview(id)
   cmd('breaks '..id)
   assert(timer==before and not before.canceled)
   while nav[1]:IsShown() do nav[1].scripts.OnClick() end
   for p=2,math.ceil(n/8) do nav[2].scripts.OnClick() end
   local row=programRows[(n-1)%8+1]
   assert(row.item==clip)
   if id==1 and n>=9 and n<=11 then
    -- Booty Bay's talk adds more pages after these older breaks.
    assert(nav[1]:IsShown() and nav[2]:IsShown())
    assert(row.title.text==({[9]="Seven",[10]="The Peach",[11]="Eight Shells"})[n] and row.detail.text=="Jack and Penny")
    assert(row.time.text==({[9]="0:33",[10]="0:30",[11]="0:13"})[n])
    for empty=#app.stations[id].breaks-8+1,8 do assert(not programRows[empty]:IsShown()) end
    nav[1].scripts.OnClick()
    assert(programRows[8]:IsShown() and programRows[8].index==8)
    nav[2].scripts.OnClick()
    assert(row.item==clip and timer==before and not before.canceled)
   end
   row.scripts.OnClick()
   assert(before.canceled and app.db.station==id and app.track==clip and timer.seconds==clip.seconds)
   finishProgram()
   assert(app.track.title==upcoming.title and not app.track.isBreak)
  end
 end
 local saved=app.stations[5].breaks
 local extra={}
 for n=1,9 do extra[n]={isBreak=true,title='News • Spot '..n,path='spot'..n,seconds=5} end
 app.stations[5].breaks=extra
 cmd('breaks 5')
 nav[2].scripts.OnClick()
 assert(programRows[1].item==extra[9] and not programRows[2]:IsShown())
 programRows[1].scripts.OnClick()
 cmd('breaks 5')
 assert(nav[1]:IsShown() and programRows[1].title.text=='Spot 9')
 back.scripts.OnClick()
 stationGuide:Hide()
 app.stations[5].breaks=saved
 cmd('power')
end

-- All five series follow air order without changing local rotation or story bookmarks.
do
 local swap=nav[3]
 cmd("shows 13")
 local previous=timer
 cmd("shows")
 programRows[5].scripts.OnClick(nil,"RightButton")
 assert(programRows[3].item==actualEpisodes[13] and programRows[3].detail.text=="Trade Chat AM #13")
 back.scripts.OnClick()
 assert(programRows[5].index==13 and timer==previous)
 storiesButton.scripts.OnClick()
 assert(swap:IsShown() and swap.text=="Series")
 swap.scripts.OnClick()
 assert(swap.text=="Stories" and programRows[1].detail.text=="5 episodes")
 programRows[1].scripts.OnClick(nil,"RightButton")
 assert(programRows[2].item==actualEpisodes[9] and not swap:IsShown())
 back.scripts.OnClick()
 assert(programRows[1].title.text=="Am I the Ninja?" and timer==previous)
 programRows[1].scripts.OnClick()
 assert(app.track==actualEpisodes[1] and previous.canceled)
 local last,spot=app.db.lastPlayed[4],app.db.lastBreak[4]
 cmd("next")
 assert(app.track==actualEpisodes[9])
 cmd("power")
 cmd("series")
 assert(programRows[1].detail.text=="Resume 2/5" and not app.storyBookmark(1))
 programRows[1].scripts.OnClick()
 assert(app.track==actualEpisodes[9])
 local held=timer
 cmd("series 0")
 cmd("series invalid")
 cmd("series 1 6")
 assert(timer==held and not held.canceled)
 cmd("stories 1 2")
 cmd("series 1")
 assert(app.track==actualEpisodes[9] and app.storyBookmark(1)==2)
 timer.callback()
 assert(app.track==actualEpisodes[13])
 timer.callback()
 assert(app.track==actualEpisodes[18] and app.storyBookmark(1,app.series)==4)
 timer.callback()
 assert(app.track==actualEpisodes[23] and app.storyBookmark(1,app.series)==5)
 timer.callback()
 assert(not app.on and not app.storyBookmark(1,app.series) and app.storyBookmark(1)==2)
 assert(last==app.db.lastPlayed[4] and spot==app.db.lastBreak[4])
 cmd("stories 1 "..#app.stories[1].chapters)
 timer.callback()
 cmd("2")
 assert(#app.series==5)
 for n,sequence in ipairs({{1,9,13,18,23},{2,6,12,16,19},{3,10,15,22,24},{4,7,11,17,21},{5,8,14,20}}) do
  cmd("series "..n.." 1")
  for i,episode in ipairs(sequence) do
   assert(app.story.catalog==app.series and app.track==actualEpisodes[episode])
   assert(app.storyBookmark(n,app.series)==i and timer.seconds==app.track.seconds)
   timer.callback()
  end
  assert(not app.story and not app.on and app.db.station==2 and not app.storyBookmark(n,app.series))
 end
end

-- Reels use the same files as the station but never consume local history.
do
 cmd("2")
 local active=timer
 cmd("shows")
 assert(storiesButton:IsShown())
 storiesButton.scripts.OnClick()
 assert(not storiesButton:IsShown() and programRows[1].title.text=="The Lakeshire Letters")
 local seconds=math.floor(292.319+actualEpisodes[14].seconds+.5)
 assert(programRows[1].detail.text=="6 chapters" and programRows[1].time.text==string.format("%d:%02d",math.floor(seconds/60),seconds%60))
 assert(app.stories[1].chapters[6].item==actualEpisodes[14])
 assert(programRows[4].title.text=="The Fifth Seat" and programRows[4].detail.text=="5 chapters")
 assert(programRows[5].title.text=="The Drum at the Lift" and programRows[5].detail.text=="4 chapters")
 assert(app.stories[5].chapters[4].item==app.stations[6].breaks[4])
 assert(programRows[6].title.text=="Night Rounds" and programRows[6].detail.text=="4 chapters")
 assert(programRows[7].title.text=="The Netherwave Relay" and programRows[7].detail.text=="4 chapters")
 assert(app.stories[7].chapters[4].item==actualEpisodes[16])
 for n=1,3 do assert(app.stories[7].chapters[n].item==app.stations[7].breaks[n]) end
 assert(programRows[8]:IsShown() and programRows[8].title.text=="The Forge Band")
 assert(programRows[8].detail.text=="4 chapters")
 for n=1,4 do assert(app.stories[8].chapters[n].item==app.stations[2].breaks[n]) end
 for n=1,3 do assert(app.stories[6].chapters[n].item==app.stations[8].breaks[n]) end
 for n,index in ipairs({2,4,7,11,17}) do
  assert(app.stories[4].chapters[n].item==actualEpisodes[index])
 end
 assert(nav[2]:IsShown())
 nav[2].scripts.OnClick()
 assert(programRows[1].title.text=="The Red Linen Shirt" and programRows[2].title.text=="Six Fishing Poles")
 assert(programRows[3].title.text=="The Night Shift" and programRows[8]:IsShown() and not nav[2]:IsShown())
 assert(programRows[8].title.text=="Biscuit and the Tram" and #app.stories[16].chapters==3)
 for n,pair in ipairs({{3,10},{2,9},{4,7}}) do
  local part=app.stories[16].chapters[n]
  assert(part.id==pair[1] and part.item==app.stations[pair[1]].breaks[pair[2]])
 end
 assert(programRows[7].title.text=="The Little Sail" and app.stories[15].chapters[2].item==actualEpisodes[22])
 assert(programRows[6].title.text=="Page Two" and app.stories[14].chapters[2].item==actualEpisodes[21])
 assert(programRows[5].title.text=="Front Row Seat")
 for n,index in ipairs({9,10,12,15}) do assert(app.stories[13].chapters[n].item==actualEpisodes[index]) end
 assert(programRows[4].title.text=="The Longest Dozen" and programRows[4].detail.text=="5 chapters")
 assert(app.stories[12].chapters[5].item==app.stations[5].breaks[5])
 assert(app.stories[12].chapters[3].item==app.stations[3].breaks[3])
 assert(app.stories[12].chapters[4].item==app.stations[5].breaks[4])
 for n,index in ipairs({7,11,13}) do assert(app.stories[11].chapters[n].item==actualEpisodes[index]) end
 assert(app.stories[11].chapters[4].item==app.stations[1].breaks[7])
 programRows[1].scripts.OnEnter()
 assert(GameTooltip.lines[2]:find("Exalted With Your Ex • Song"))
 local duration=programRows[1].time.text
 local dj=app.db.dj
 cmd("dj off")
 assert(duration~=programRows[1].time.text)
 programRows[1].scripts.OnClick(nil,"RightButton")
 assert(programRows[2].time.text=="3:09" and programRows[2].title.text=="Exalted With Your Ex")
 cmd("dj always")
 assert(programRows[2].time.text=="3:17")
 back.scripts.OnClick()
 assert(programRows[1].index==9 and programRows[1].time.text==duration and nav[1]:IsShown())
 nav[1].scripts.OnClick()
 assert(programRows[1].index==1 and timer==active)
 app.db.dj=dj
 programRows[2].scripts.OnEnter()
 assert(GameTooltip.lines[1]:find("Arena Showers"))
 programRows[2].scripts.OnClick(nil,"RightButton")
 assert(programRows[5].title.text=="Three Sixteens" and programRows[5].detail.text=="Booty Bay Beats")
 assert(timer==active and not active.canceled)
 programRows[4].scripts.OnClick()
 assert(active.canceled and app.story.index==4 and app.story.number==2)
 local held=timer
 cmd("stories 1 99")
 cmd("stories invalid")
 assert(timer==held and not held.canceled)
 cmd("next")
 assert(app.track.title=="Bay News • Three Sixteens")
 held.callback()
 assert(app.story.index==5)
 cmd("next")
 assert(app.story.index==6 and app.track==actualEpisodes[12] and app.db.station==4)
 cmd("next")
 assert(not app.on and not app.story and app.db.station==2)
 local saved={}
 for id=1,8 do saved[id]={app.db.lastPlayed[id],app.db.lastBreak[id]} end
 for n,reel in ipairs(app.stories) do
  cmd("stories "..n)
  for i,chapter in ipairs(reel.chapters) do
   assert(app.story.index==i and app.track==chapter.item and app.db.station==chapter.id)
   assert(timer.seconds==chapter.item.seconds and not app.upcomingBreak(chapter.id))
   local t=timer
   t.callback()
   local current=app.track
   t.callback()
   assert(app.track==current)
  end
  assert(not app.track and not app.story and not app.on and app.db.station==2)
 end
 for id=1,8 do assert(app.db.lastPlayed[id]==saved[id][1] and app.db.lastBreak[id]==saved[id][2]) end
 local song=app.stories[9].chapters[2].item
 local clean,alt=app.db.cleanNext[song.path],app.db.altNext[song.path]
 cmd("dj off")
 cmd("stories 9 2")
 assert(app.track==song.clean and app.track.title==song.title and timer.seconds==song.clean.seconds)
 cmd("power")
 local original=PlaySoundFile
 function PlaySoundFile(path) return path~=song.clean.path,42 end
 cmd("resume 9")
 assert(app.track==song and timer.seconds==song.seconds)
 PlaySoundFile=original
 timer.callback()
 assert(app.track==app.stations[3].breaks[2])
 timer.callback()
 assert(not app.on and app.db.station==2 and not app.storyBookmark(9))
 assert(app.db.cleanNext[song.path]==clean and app.db.altNext[song.path]==alt)
 app.db.dj=dj
 cmd("4")
 local pending=timer
 cmd("stories 3 2")
 pending.callback()
 assert(pending.canceled and app.story.index==2)
 cmd("mix")
 assert(not app.story and app.mix)
 cmd("stories 1")
 assert(not app.mix and app.story)
 local normal=PlaySoundFile
 function PlaySoundFile() return false end
 local running=timer
 cmd("stories 2")
 assert(timer==running and app.story.number==1)
 running.callback()
 assert(not app.on and not app.story)
 PlaySoundFile=normal
 assert(app.storyBookmark(1)==2 and app.storyBookmark(3)==2)
 cmd("resume 1")
 assert(app.story.index==2 and app.story.number==1)
 cmd("stories 1")
 assert(app.story.index==1)
 local abandoned=timer
 cmd("4")
 abandoned.callback()
 assert(abandoned.canceled and not app.story and app.on)
 cmd("power")
end

-- The radio that was open at logout is open again at login; a closed one stays closed.
do
 cmd("mini")
 login.scripts.OnEvent(login,"PLAYER_LOGOUT")
 assert(app.db.open==true and app.db.compact==true)
 WoWFMCompact:Hide()
 login.scripts.OnEvent()
 assert(WoWFMCompact:IsShown() and not WoWFMPanel:IsShown())
 WoWFMCompact:Hide()
 login.scripts.OnEvent(login,"PLAYER_LOGOUT")
 assert(app.db.open==false)
 login.scripts.OnEvent()
 assert(not WoWFMCompact:IsShown() and not WoWFMPanel:IsShown())
end

-- Chapter bookmarks survive login, preserve the home preset, and stay independent.
do
 cmd("2")
 cmd("stories 5 2")
 assert(app.db.storyHome==2 and app.db.station==6)
 local stale=timer
 login.scripts.OnEvent()
 stale.callback()
 assert(app.db.station==2 and not app.db.storyHome and not app.on)
 assert(app.storyBookmark(5)==2 and app.storyBookmark(3)==2)
 cmd("stories")
 local row=programRows[5]
 assert(row.detail.text=="Resume 2/4")
 local chapters=app.stories[5].chapters
 local remaining=math.floor(chapters[2].item.seconds+chapters[3].item.seconds+chapters[4].item.seconds+.5)
 assert(row.time.text==string.format("%d:%02d",math.floor(remaining/60),remaining%60))
 row.scripts.OnEnter()
 assert(GameTooltip.lines[5]:find("restart chapter 2"))
 row.scripts.OnClick()
 assert(app.story.number==5 and app.story.index==2)
 cmd("stories")
 assert(row.detail.text=="Playing 2/4")
 timer.callback()
 assert(app.storyBookmark(5)==3 and row.detail.text=="Playing 3/4")
 cmd("power")
 assert(not app.on and app.db.station==2 and not app.db.storyHome)
 cmd("resume 5")
 assert(app.story.index==3 and app.track==chapters[3].item)
 timer.callback()
 assert(app.storyBookmark(5)==4 and app.track==chapters[4].item)
 timer.callback()
 assert(not app.storyBookmark(5) and app.storyBookmark(3)==2)
 cmd("2")
 local held=timer
 cmd("resume 5")
 cmd("resume invalid")
 assert(timer==held and not held.canceled)
 local marks=app.db.storyBookmarks
 marks[app.stories[5].title]="Retired chapter"
 assert(not app.storyBookmark(5))
 app.db.storyBookmarks=false
 assert(not app.storyBookmark(3))
 app.db.storyBookmarks=marks
 cmd("power")
end

-- A custom FM mix is a draft until Play mix. Keep a selected local song running.
do
 breaks.set(nil,'three')
 cmd("3")
 local held=timer
 cmd("guide")
 mixButton.scripts.OnEnter(mixButton)
 assert(GameTooltip.lines[2]=="Music per round • 114 songs • 7:20:17")
 mixButton.scripts.OnLeave()
 mixButton.scripts.OnClick(nil,"RightButton")
 assert(playMix.enabled and playMix:IsShown() and not mixButton:IsShown())
 assert(guideHeading.text=="114 songs • 7:20:17" and guideRows[1].check:IsShown())
 assert(not guideRows[4].check:IsShown())
 guideRows[4].scripts.OnEnter()
 assert(app.stationTip.headerRule:IsShown() and not app.stationTip.footerRule:IsShown())
 local talkTime=0
 for _,episode in ipairs(actualEpisodes) do talkTime=talkTime+episode.seconds end
 talkTime=math.floor(talkTime+.5)
 assert(app.stationTip.labels[2].text:find(#actualEpisodes.." episodes") and
        app.stationTip.labels[2].text:find(string.format("%d:%02d",math.floor(talkTime/60),talkTime%60)))
 guideRows[4].scripts.OnLeave()
 mixAll.scripts.OnClick()
 assert(mixAll.text=="All" and not playMix.enabled)
 assert(not guideRows[1].check:IsShown() and guideHeading.text=="Pick at least 2")
 guideRows[3].scripts.OnEnter()
 assert(app.stationTip.labels[3].text:find("add to mix") and app.stationTip.labels[4].text:find("0 songs • 0:00"))
 guideRows[3].scripts.OnClick()
 assert(app.stationTip.labels[3].text:find("remove") and app.stationTip.labels[4].text:find("18 songs • 1:03:03"))
 guideRows[4].scripts.OnClick()
 assert(not playMix.enabled and guideRows[4].program.text=="Talk • FM only")
 playMix.scripts.OnClick()
 assert(stationGuide:IsShown() and not app.mix and held==timer)
 guideRows[7].scripts.OnClick()
 assert(playMix.enabled and guideRows[7].program.text=="13 songs • 48:56")
 assert(guideRows[7].check:IsShown() and guideHeading.text=="31 songs • 1:51:59")
 assert(app.stationTip.labels[4].text:find("31 songs • 1:51:59"))
 local song=app.stations[7].tracks[1].clean
 local original=song.seconds
 song.seconds=original+3600
 guideHeading.maxChars=14
 stationGuide.Refresh()
 assert(guideHeading.text=="2:51:59 music" and guideRows[7].program.text=="13 songs • 1:48:56")
 song.seconds=original
 guideHeading.maxChars=nil
 guideRows[3].scripts.OnLeave()
 stationGuide.Refresh()
 playMix.scripts.OnClick()
 assert(app.mix and held==timer and not held.canceled and not stationGuide:IsShown())
 local session=app.mix
 cmd("mix edit")
 mixAll.scripts.OnClick()
 back.scripts.OnClick()
 assert(app.mix==session and not app.db.mixStations[1] and queueButton:IsShown())
 for _,r in ipairs(guideRows) do assert(not r.check:IsShown()) end
 stationGuide:Hide()
 local subset={}
 for n=1,15 do
  local id=app.db.station
  assert((id==3 or id==7) and not app.track.isBreak)
  assert(not subset[app.track.title])
  subset[app.track.title]=true
  if n%4==0 then subset={} end
  for _,slot in ipairs(app.mixLineup()) do assert(slot.id==3 or slot.id==7) end
  finishProgram()
  if n%3==0 then assert(app.track.isBreak and app.db.station==id) finishProgram() end
 end
 assert(app.db.station==3 or app.db.station==7)
 cmd("power")
 assert(not app.mix and not app.on and app.db.station==3)
 login.scripts.OnEvent()
 cmd("1")
 held=timer
 cmd("mix")
 assert(held.canceled and app.mix and (app.db.station==3 or app.db.station==7))
 cmd("mix edit")
 assert(guideRows[1].program.text=="15 songs • 51:16" and not guideRows[1].check:IsShown())
 mixAll.scripts.OnClick()
 playMix.scripts.OnClick()
 assert(not app.db.mixStations and app.mix.home==1)
 cmd("power")
 assert(app.db.station==1)
 app.db.mixStations={[4]=true,[5]=true,[99]=true}
 local ids,count=app.savedMix()
 assert(count==7 and not ids[4] and not ids[99])
 app.db.mixStations=nil
end

-- FM Mix covers each library once per round.
do
 math.randomseed(149)
 breaks.set(nil,'three')
 cmd("3")
 local active=timer
 cmd("queue")
 assert(not app.mix and timer==active)
 cmd("mix")
 cmd("queue")
 assert(library:IsShown() and programRows[1].item==app.mixNext() and timer==active)
 back.scripts.OnClick()
 stationGuide:Hide()
 cmd("guide")
 assert(queueButton:IsShown())
 queueButton.scripts.OnClick()
 assert(library:IsShown() and not queueButton:IsShown() and not nav[3]:IsShown())
 assert(nav[2]:IsShown() and programRows[1].item==app.mixNext())
 local before=app.mixLineup()
 assert(before[3].item.isBreak and before[3].id==before[2].id)
 nav[2].scripts.OnClick()
 local picked=programRows[2]
 assert(picked.slot.entry and picked.item==before[10].item)
 picked.scripts.OnMouseDown()
 picked.scripts.OnClick()
 assert(not nav[1]:IsShown() and programRows[1].item==before[10].item)
 assert(app.mixNext()==before[10].item and timer==active and not active.canceled)
 local spot=programRows[3]
 spot.scripts.OnMouseDown()
 spot.scripts.OnClick()
 assert(app.mixNext()==before[10].item)
 local row=programRows[2]
 row.scripts.OnEnter()
 row.scripts.OnMouseDown()
 finishProgram()
 assert(app.track.title==before[10].item.title and GameTooltip.text==row.item.title)
 local nextSong=app.mixNext()
 row.scripts.OnClick()
 assert(nextSong==app.mixNext())
 finishProgram()
 assert(programRows[1].item==app.upcomingBreak(app.db.station))
 local due=programRows[1].item
 local promoted=programRows[4].item
 programRows[4].scripts.OnMouseDown()
 programRows[4].scripts.OnClick()
 assert(programRows[1].item==due and app.mixNext()==promoted)
 finishProgram()
 assert(app.track==due and programRows[1].item==promoted)
 finishProgram()
 assert(app.track.title==promoted.title)
 breaks.set(nil,'off')
 for _,slot in ipairs(app.mixLineup()) do assert(not slot.item.isBreak) end
 cmd('mix')
 assert(not library:IsShown() and not queueButton:IsShown())
 cmd('power')
end

do
 math.randomseed(321)
 breaks.set(nil,'three')
 local count=0
 for _,s in ipairs(app.stations) do if s.band=="FM" then count=count+#s.tracks end end
 cmd("3")
 local original=timer
 cmd("guide")
 assert(mixButton:IsShown())
 mixButton.scripts.OnClick()
 assert(not stationGuide:IsShown() and timer==original and not original.canceled and app.mix)
 local previous
 for round=1,24 do
  local seen={}
  local lineup=app.mixLineup()
  local idx=1
  for pos=1,count do
   local id=app.db.station
   local station=app.stations[id]
   assert(id~=previous and station.band=="FM" and not app.track.isBreak)
   assert(not seen[app.track.title])
   previous,seen[app.track.title]=id,true
   local song,version,nextId=app.mixNext()
   assert(nextId~=id and song==app.mixNext())
   local spot=app.upcomingBreak(id)
   if spot then assert(lineup[idx].item==spot) idx=idx+1 end
   if pos<count then
    assert(lineup[idx].item==song and lineup[idx].id==nextId and lineup[idx].version==version)
    idx=idx+1
   end
   finishProgram()
   if ((round-1)*count+pos)%3==0 and #station.breaks>0 then
    assert(spot and app.track==spot and app.track.isBreak and app.db.station==id)
    assert(app.mixNext()==song)
    finishProgram()
   end
   assert((app.track==version or song.lines) and app.track.title==song.title and app.db.station==nextId)
  end
 end
 local held=timer
 cmd("mix")
 assert(not app.mix and timer==held and not held.canceled)
 breaks.set(nil,'off')
 cmd("3")
 cmd("mix")
 local predicted=app.mixNext()
 local skipped=timer
 cmd("next")
 assert(skipped.canceled and app.track.title==predicted.title)
 skipped.callback()
 assert(app.track.title==predicted.title)
 cmd(tostring(app.db.station))
 assert(not app.mix and app.track.title==predicted.title)
 cmd("mix")
 for n=1,count do finishProgram() assert(not app.track.isBreak) end
 cmd("power")
 assert(not app.mix and not app.on and timer.canceled)
 local normal=PlaySoundFile
 local calls=0
 function PlaySoundFile() calls=calls+1 assert(calls<=3*count) return false end
 cmd("mix")
 assert(not app.mix and not app.track and app.problem and calls>=count)
 PlaySoundFile=normal
 cmd("mix")
 assert(app.mix and app.track and not app.problem)
 local missing=app.mixNext()
 local unavailable={[missing.path]=true}
 if missing.clean then unavailable[missing.clean.path]=true end
 if missing.alternate then unavailable[missing.alternate.path]=true end
 for _,line in ipairs(missing.lines or {}) do unavailable[line.path]=true end
 function PlaySoundFile(path) return not unavailable[path],42 end
 cmd("next")
 assert(app.mix and not app.problem and app.track and app.track.title~=missing.title)
 PlaySoundFile=normal
 cmd("shows 10")
 assert(not app.mix and app.track==actualEpisodes[10])
 cmd("power")
end
-- The compact receiver updates independently when the larger face is hidden.
do
 local dial,name,title,mode,elapsed=unpack(miniLabels)
 assert(WoWFMCompact.width==453 and WoWFMCompact.height==96)
 assert(dial.point[4]+dial.width/2 < name.point[4]-name.width/2)
 assert(title.width==240 and title.point[4]+title.width/2<=350)
 assert(mode.point[4]+mode.width/2<miniRail.point[4])
 assert(miniRail.point[4]+miniRail.width<elapsed.point[4]-elapsed.width/2)
 local prefs=app.settings._optionsTables["WoWFM-display"].func().args
 prefs.hideProgress.set(nil,true)
 local previousDJ=app.db.dj
 app.db.dj="always"
 local song=app.stations[1].tracks[1]
 app.db.altNext[song.path]=false
 -- The countdown is for the record's own intro, so set its spoken lines and back-announces aside.
 local songLines,songBacks=song.lines,song.backs
 song.lines,song.backs=nil,nil
 title.fitLimit=10
 app.tune(1,true,1)
 cmd("mini")
 assert(title.text==song.title and title.fontSize==10)
 local countdown=string.format("0:%02d",math.ceil(song.intro))
 assert(mode.text=="SONG IN" and elapsed.text==countdown and not miniRail.visible)
 assert(faceText[3].text=="DJ  "..countdown)
 local held=timer
 prefs.timeLeft.set(nil,true)
 assert(mode.text=="SONG IN" and elapsed.text==countdown and timer==held)
 uptime=uptime+1
 WoWFMCompact.scripts.OnUpdate(WoWFMCompact,.3)
 assert(elapsed.text==string.format("0:%02d",math.ceil(song.intro)-1))
 uptime=uptime+song.intro-1+(song.seconds-song.intro)/2
 WoWFMCompact.scripts.OnUpdate(WoWFMCompact,.3)
 assert(mode.text=="ON AIR" and miniRail.visible and miniFill.visible)
 assert(math.abs(miniFill.width-62)<.001 and elapsed.text:find(":"))
 local left=math.ceil((song.seconds-song.intro)/2)
 assert(elapsed.text==string.format("-%d:%02d",math.floor(left/60),left%60))
 assert(faceText[3].text==elapsed.text)
 prefs.hideProgress.set(nil,false)
 assert(not miniRail.visible and not miniFill.visible and timer==held and not held.canceled)
 assert(elapsed.text:sub(1,1)=="-")
 prefs.timeLeft.set(nil,false)
 assert(elapsed.text:sub(1,1)~="-" and timer==held)
 prefs.hideProgress.set(nil,true)
 title.fitLimit=nil
 local saved=app.track.title
 app.track.title="The Very Long Road Home Through the Mountains"
 title.maxChars=20
 faceText[4].maxChars=18
 app.refresh()
 assert(title.text=="The Very Long Road …" and faceText[4].text=="The Very Long …")
 local function advanceClock(seconds)
  uptime=uptime+seconds
  WoWFMCompact.scripts.OnUpdate(WoWFMCompact,.3)
 end
 advanceClock(3.9)
 assert(title.text=="The Very Long Road …")
 advanceClock(.2)
 assert(title.text=="… Home Through the …" and faceText[4].text=="… Road Home …")
 app.refresh()
 assert(title.text=="… Home Through the …")
 displays[2].scripts.OnEnter(displays[2])
 assert(GameTooltip.text==app.track.title)
 advanceClock(4)
 assert(title.text=="… Mountains")
 advanceClock(4)
 assert(title.text=="The Very Long Road …")
 local function checkPages(label,limit,original)
  local first=label.text
  local parts={}
  for n=1,32 do
   assert(not label:IsTruncated() and label.fontSize==12)
   local fragment=label.text:gsub("^…",""):gsub("…$","")
   assert(not fragment:find("^́"))
   parts[#parts+1]=fragment
   advanceClock(4)
   if label.text==first then break end
  end
  assert(#parts>1 and #parts<=limit and table.concat(parts)==original)
 end
 title.maxChars=9
 faceText[4].maxChars=8
 app.track.title="Åß界GoldśhireÉléphant🦁Grimß"
 app.refresh()
 checkPages(title,6,app.track.title)
 checkPages(faceText[4],7,app.track.title)
 app.track.title="The EverstillBridgeworker Returns"
 app.refresh()
 assert(title.text=="The …")
 advanceClock(4)
 assert(title.text=="… Everst…")
 advanceClock(4)
 assert(title.text=="…illBrid…")
 advanceClock(4)
 assert(title.text=="…gewor…")
 advanceClock(4)
 assert(title.text=="…ker …")
 advanceClock(4)
 assert(title.text=="… Returns")
 assert(GameTooltip.text==app.track.title)
 title.maxChars=nil
 WoWFMPanel.scripts.OnEvent(WoWFMPanel,"UI_SCALE_CHANGED")
 assert(title.text==app.track.title and timer==held and not held.canceled)
 faceText[4].maxChars=nil
 app.track.title=saved
 GameTooltip:Hide()
 cmd("stories 1 4")
 cmd("mini")
 assert(dial.text=='1337 AM' and name.text=='Trade Chat AM')
 assert(mode.text=='4/6' and title.text=='The Other End' and title.fontSize==12)
 local button=displays[2]
 button.scripts.OnEnter(button)
 timer.callback()
 assert(GameTooltip.text==app.track.title and mode.text=='5/6' and title.text=='Two Hinges')
 assert(dial.text=='92.5 FM' and WoWFMCompact:IsShown())
 timer.callback()
 assert(dial.text=='1337 AM' and mode.text=='6/6' and title.text=='One More Pass')
 timer.callback()
 assert(mode.text=='OFF' and elapsed.text=="" and not miniFill.visible and not miniRail.visible)
 GameTooltip:Hide()
 app.db.dj=previousDJ
 song.lines,song.backs=songLines,songBacks
end
-- Follow a broadcast while the receiver is hidden. Hover must never consume audio.
do
 cmd("stories 1 4")
 login.scripts.OnClick(login,"RightButton")
 assert(not WoWFMCompact:IsShown() and not WoWFMPanel:IsShown())
 local held=timer
 login.scripts.OnEnter(login)
 assert(GameTooltip.text:find("Trade Chat AM") and GameTooltip.lines[1]:find("4/6"))
 assert(GameTooltip.lines[3]:find("The Lion's Rest") and GameTooltip.lines[3]:find("Two Hinges"))
 local stamp=GameTooltip.lines[1]
 uptime=uptime+1
 hoverTick()
 assert(stamp~=GameTooltip.lines[1] and timer==held and not held.canceled)
 held.callback()
 assert(GameTooltip.text:find("The Lion's Rest") and GameTooltip.lines[3]:find("One More Pass"))
 timer.callback()
 assert(GameTooltip.text:find("Trade Chat AM") and GameTooltip.lines[3]:find("Standby follows"))
 timer.callback()
 assert(GameTooltip.lines[1]=="Standby" and not app.on)
 login.scripts.OnClick(login,"MiddleButton")
 assert(stationGuide:IsShown() and not app.launcher.ticker:IsShown() and not GameTooltip:IsShown())
 stationGuide:Hide()
 breaks.set(nil,'three')
 local dj=app.db.dj
 app.db.dj="always"
 app.tune(3,true,1)
 cmd("mix")
 login.scripts.OnEnter(login)
 assert(GameTooltip.lines[1]:find("Song in") and GameTooltip.lines[2]==app.track.title)
 uptime=uptime+app.track.intro+.2
 hoverTick()
 assert(GameTooltip.lines[1]:find("FM Mix"))
 finishProgram()
 finishProgram()
 local due=app.upcomingBreak(app.db.station)
 assert(GameTooltip.lines[3]=="Next • "..due.title)
 assert(GameTooltip.lines[4]:find(app.mixNext().title,1,true))
 finishProgram()
 assert(GameTooltip.lines[2]==due.title and GameTooltip.lines[3]:find(app.mixNext().title,1,true))
 GameTooltip:SetOwner(guideRows[1],"ANCHOR_RIGHT")
 GameTooltip:SetText("Another tooltip")
 hoverTick()
 assert(not app.launcher.ticker:IsShown() and GameTooltip:IsShown() and GameTooltip.text=="Another tooltip")
 GameTooltip:Hide()
 cmd("power")
 app.db.dj=dj
end
-- Fault injection on a local station. Never let a failed path stall the dial.
local attempts,unavailable={},{}
function PlaySoundFile(path)
 attempts[path]=(attempts[path] or 0)+1
 assert(attempts[path]<20, "unbounded audio retry")
 if unavailable[path] then return false end
 return true,42
end
local test=app.stations[10]
local a,b=test.tracks[1],test.tracks[2]
test.breaks={{isBreak=true,path='x',title='ID X',seconds=3},
             {isBreak=true,path='y',title='ID Y',seconds=4}}
app.db.lastPlayed[10]=nil
app.db.lastBreak[10]=nil
breaks.set(nil,'three')
unavailable.a,unavailable.x=true,true
cmd('10')
assert(app.track==b and app.preview(10)==b)
finishProgram()
finishProgram()
assert(app.upcomingBreak(10)==test.breaks[1])
finishProgram()
assert(app.track==test.breaks[2] and app.db.lastBreak[10]==2)
finishProgram()
finishProgram()
finishProgram()
assert(app.upcomingBreak(10)==test.breaks[2] and attempts.x==1 and attempts.a==1)
unavailable.y=true
finishProgram()
assert(app.track==b and not app.problem and attempts.y==2)
unavailable.b=true
finishProgram()
assert(not app.track and app.problem and not app.preview(10))
unavailable={}
cmd('10')
assert(app.track==a and not app.problem and attempts.a==2)
-- The last completed B before loss of signal still counts.
finishProgram()
finishProgram()
assert(app.track==test.breaks[1] and attempts.x==2)
cmd('power')

-- The new multi-song policy is opt-in. A skip spends a title, not a break.
breaks.set(nil,'off')
do
 local option=app.settings._optionsTables["WoWFM-play"].func().args.afterPass
 assert(option.get()=="loop")
 app.db.dj="off"
 cmd("3")
 local first=app.track
 option.set(nil,"standby")
 assert(option.get()=="standby" and not app.afterSolo(3))
 for i=2,#app.stations[3].tracks do timer.callback() end
 assert(first~=app.track and app.soloHint(3)=="Next • Standby")
 timer.callback()
 assert(not app.on and not app.track)
 option.set(nil,"mix")
 cmd("3")
 for i=2,#app.stations[3].tracks do app.nextTrack() end
 assert(app.soloHint(3)=="Next • FM Mix")
 app.nextTrack()
 assert(app.mix and app.db.station~=3)
 cmd("power")
 cmd("3")
 for _,song in ipairs(app.stations[3].tracks) do
  if song.title~=app.track.title then
   unavailable[song.path],unavailable[(song.clean or song).path]=true,true
   if song.alternate then unavailable[song.alternate.path]=true end
  end
 end
 timer.callback()
 assert(app.mix and app.db.station~=3)
 unavailable={}
 cmd("power")
 option.set(nil,"loop")
 app.db.dj="always"
end
-- Once a clean song fails, do not play its detached lead again on this tune.
app.db.lastPlayed[3]=nil
local only=app.stations[3].tracks[1]
-- These checks follow the record's own versions, so Stormwind's first song keeps its
-- spoken lines and back-announces aside everywhere except the song-count loop.
local onlyLines,onlyBacks=only.lines,only.backs
only.lines,only.backs=nil,nil
app.stations[3].tracks={only}
app.db.altNext[only.path]=true
unavailable[only.clean.path]=true
cmd('3')
assert(app.track==only.alternate)
timer.callback()
assert(app.track==only)
local _,backup=app.preview(3)
assert(backup==only)
timer.callback()
assert(app.track==only and attempts[only.alternate.path]==1)
cmd('power')
unavailable={}
cmd('3')
assert(app.track==only.alternate)
do
 local option=app.settings._optionsTables["WoWFM-play"].func().args.solo
 assert(option.get()=="loop")
 local lead=timer
 option.set(nil,"standby")
 assert(timer==lead and not lead.canceled and option.get()=="standby")
 lead.callback()
 assert(app.track==only.clean and app.on and app.afterSolo(3)=="standby")
 displays[1].scripts.OnEnter(displays[1])
 assert(GameTooltip.lines[1]=="Next • Standby")
 local ending=timer
 ending.callback()
 assert(not app.on and not app.track and app.db.station==3)
 app.db.mixStations={[3]=true,[5]=true}
 app.db.dj="off"
 breaks.set(nil,'three')
 cmd("3")
 option.set(nil,"mix")
 ending.callback()
 assert(app.track==only.clean and not app.mix)
 login.scripts.OnEnter(login)
 assert(GameTooltip.lines[3]=="Next • FM Mix")
 login.scripts.OnLeave(login)
 timer.callback()
 assert(app.mix and app.db.station==5 and app.mix.finished==1)
 timer.callback()
 assert(app.mix.finished==2 and app.upcomingBreak(app.db.station))
 timer.callback()
 assert(app.mix.finished==0 and app.track.isBreak)
 timer.callback()
 local id=app.db.station
 cmd("mix")
 assert(not app.mix and not app.afterSolo(id))
 timer.callback()
 assert(app.db.station==id and not app.mix)
 cmd("power")
 cmd("breaks 3 1")
 assert(not app.afterSolo(3))
 cmd("guide")
 assert(guideRows[3].program.text=="Now • Three Copies" and guideRows[3].genre.text=="Penny")
 guideRows[3].scripts.OnEnter()
 assert(app.stationTip.labels[4].text=="Penny • Three Copies")
 guideRows[3].scripts.OnLeave()
 timer.callback()
 assert(guideRows[3].genre.text==app.stations[3].genre)
 stationGuide:Hide()
 assert(app.afterSolo(3)=="mix")
 cmd("2")
 assert(not app.afterSolo(2))
 cmd("shows 1")
 assert(not app.afterSolo(4))
 cmd("stories 9 2")
 assert(app.story and not app.afterSolo(3))
 timer.callback()
 assert(app.story.index==3 and not app.mix)
end
cmd('power')
do
 assert(not app.on and #powerButtons==2)
 cmd("sleep 30")
 assert(not app.sleep)
 cmd("shows 1")
 local program=timer
 for _,b in ipairs(powerButtons) do
  for _,expected in ipairs({"end",15,30,60,false}) do
   b.scripts.OnClick(b,"RightButton")
   assert((app.sleepMinutes or app.sleep or false)==expected and not program.canceled)
   if type(expected)=="number" then assert(app.sleepLabel()=="Standby in "..expected.." min") end
  end
 end
 cmd("sleep 180")
 local old=timer
 cmd("sleep 181")
 cmd("sleep 0")
 cmd("sleep 1.2")
 assert(timer==old and old.seconds==10800 and not old.canceled)
 cmd("sleep 2")
 local alarm=timer
 uptime=uptime+61
 assert(app.sleepLabel()=="Standby in 1 min" and old.canceled)
 cmd("2")
 old.callback()
 assert(app.on and app.sleep and program.canceled)
 WoWFMPanel:Hide()
 alarm.callback()
 assert(not app.on and not app.sleep and timer.canceled)
 cmd("stories 1 1")
 cmd("sleep end")
 timer.callback()
 assert(not app.on and app.storyBookmark(1)==2)
 cmd("series 1 1")
 cmd("sleep 1")
 local stale=timer
 cmd("power")
 cmd("shows 2")
 stale.callback()
 assert(app.on and stale.canceled and app.storyBookmark(1,app.series)==1)
 cmd("sleep end")
 timer.callback()
 assert(not app.on)
 cmd("breaks 3 1")
 cmd("sleep end")
 cmd("1")
 assert(app.on and not app.sleep)
 cmd("power")
 app.db.dj="always"
 app.db.altNext[only.path]=true
 cmd("3")
 assert(app.track==only.alternate)
 cmd("sleep end")
 timer.callback()
 assert(app.track==only.clean and app.sleep=="end")
 timer.callback()
 assert(not app.on and not app.mix and not app.sleep)
end
do
 local prefs=app.settings._optionsTables["WoWFM-display"].func().args
 local function stamp(n) return string.format("%d:%02d",math.floor(n/60),n%60) end
 local function visible()
  local count=0
  for _,tick in ipairs(chapterTicks) do if tick.visible==true then count=count+1 end end
  return count
 end
 local function check(a,b) assert(math.abs(a-b)<.0001) end
 local mode,time=miniLabels[4],miniLabels[5]
 app.db.dj="always"
 cmd("stories 9 2")
 local held=timer
 cmd("mini")
 assert(not prefs.storyClock.get() and visible()==0)
 prefs.storyClock.set(nil,true)
 local reel=app.stories[9]
 local start=reel.chapters[1].item.seconds
 local song=reel.chapters[2].item
 assert(visible()==4 and mode.text=="SONG IN" and miniRail.visible)
 check(chapterTicks[1].point[4],126+260*start/reel.seconds)
 check(chapterTicks[2].point[4],124*start/reel.seconds)
 check(miniFill.width,124*start/reel.seconds)
 uptime=uptime+song.intro+2
 WoWFMCompact.scripts.OnUpdate(WoWFMCompact,.3)
 assert(mode.text=="2/3" and time.text==stamp(math.floor(start+song.intro+2)))
 prefs.timeLeft.set(nil,true)
 local left=stamp(math.ceil(reel.seconds-start-song.intro-2))
 assert(time.text=="-"..left and faceText[3].text=="2/3  -"..left)
 login.scripts.OnEnter(login)
 assert(GameTooltip.lines[1]:find(left.." left in story",1,true))
 login.scripts.OnLeave(login)
 prefs.hideProgress.set(nil,false)
 assert(visible()==0 and not miniRail.visible and timer==held and not timer.canceled)
 prefs.hideProgress.set(nil,true)
 cmd("dj off")
 assert(time.text=="-"..left and timer==held)
 held.callback()
 check(miniFill.width,124*(start+song.seconds)/reel.seconds)
 assert(mode.text=="3/3" and visible()==4)
 timer.callback()
 assert(visible()==0 and not app.on)
 cmd("stories 9 3")
 local cleanTotal=start+song.clean.seconds+app.track.seconds
 check(miniFill.width,124*(start+song.clean.seconds)/cleanTotal)
 cmd("series 2 5")
 assert(visible()==8 and mode.text=="5/5")
 assert(time.text=="-"..stamp(math.ceil(app.track.seconds)))
 login.scripts.OnEnter(login)
 assert(GameTooltip.lines[1]:find("left in series"))
 login.scripts.OnLeave(login)
 cmd("stories 1 4")
 assert(visible()==10)
 cmd("series 2 4")
 assert(visible()==8 and #chapterTicks==10)
 prefs.storyClock.set(nil,false)
 assert(visible()==0 and miniFill.width==1)
 prefs.timeLeft.set(nil,false)
 cmd("power")
 app.db.dj="always"
 local tested,plain=0,0
 only.lines,only.backs=onlyLines,onlyBacks
 app.stations[3].tracks=songs
 for id,station in ipairs(app.stations) do
  if station.band=="FM" then
   for i,track in ipairs(station.tracks) do
    if track.lines then
     -- Talk songs pick a version at random; the mixed-talk check covers them.
    elseif not track.intro then
     app.tune(id,true,i)
     assert(app.track==track and mode.text=="ON AIR" and time.text=="0:00")
     plain=plain+1
    else
    for _,alternate in ipairs({false,true}) do
     app.db.altNext[track.path]=alternate
     app.tune(id,true,i)
     local version=alternate and track.alternate or track
     assert(app.track==version and mode.text=="SONG IN")
     assert(time.text==stamp(math.ceil(version.intro)) and visible()==0)
     if alternate then timer.callback() else uptime=uptime+version.intro+.01 end
     WoWFMCompact.scripts.OnUpdate(WoWFMCompact,.3)
     assert(mode.text=="ON AIR" and time.text=="0:00" and miniRail.visible)
     tested=tested+1
    end
    end
   end
  end
 end
 -- Blackrock's 10 introduced and 9 plain songs moved to mixed talk.
 -- 70 plain songs after the 5 added and the two duplicate takes of I Was Just Thirsty removed on 2026-12-16.
 -- Booty Bay's 8 introduced and 7 plain songs moved to mixed talk on 2026-12-16.
 -- Stormwind's 4 introduced and 14 plain songs followed the same day.
 assert(tested==88-20-16-8 and plain==70-9-7-14)
 only.lines,only.backs=nil,nil
 app.stations[3].tracks={only}
 cmd("power")
 prefs.storyClock.set(nil,true)
 for _,dj in ipairs({"always","off"}) do
  app.db.dj=dj
  for _,catalog in ipairs({app.stories,app.series}) do
   for number,story in ipairs(catalog) do
    local total,position=0,0
    for _,ch in ipairs(story.chapters) do total=total+app.storyVersion(ch.item).seconds end
    assert(app.playStory(number,1,catalog))
    for i,ch in ipairs(story.chapters) do
     assert(app.track==app.storyVersion(ch.item) and app.story.index==i)
     assert(visible()==2*(#story.chapters-1))
     check(miniFill.width,math.max(1,124*position/total))
     position=position+app.track.seconds
     timer.callback()
    end
    assert(not app.on and visible()==0)
   end
  end
 end
 prefs.storyClock.set(nil,false)
 print(tested.." DJ countdowns and "..(#app.stories+#app.series).." timelines passed")
end
do
 app.setSolo("mix")
 app.db.mixStations={[3]=true,[5]=true}
 app.db.dj="always"
 app.db.altNext[only.path]=true
 cmd("3")
 local lead=timer
 breaks.set(nil,"one")
 assert(lead==timer and app.track==only.alternate)
 local due=app.upcomingBreak(3)
 login.scripts.OnEnter(login)
 assert(GameTooltip.lines[3]=="Next • "..due.title and GameTooltip.lines[4]=="Then • FM Mix")
 login.scripts.OnLeave(login)
 timer.callback()
 assert(app.track==only.clean and app.upcomingBreak(3)==due)
 timer.callback()
 assert(app.track==due and app.mix and app.mix.finished==0)
 cmd("dj off")
 timer.callback()
 assert(app.db.station==5 and app.upcomingBreak(5))
 local held=timer
 breaks.set(nil,"two")
 assert(timer==held and not held.canceled and not app.upcomingBreak(5))
 timer.callback()
 assert(app.mix.finished==1 and app.upcomingBreak(app.db.station))
 breaks.set(nil,"two")
 assert(app.mix.finished==1)
 breaks.set(nil,"five")
 assert(app.mix.finished==0 and not app.upcomingBreak(3))
 cmd("power")
 app.db.mixStations={[5]=true,[6]=true}
 breaks.set(nil,"one")
 cmd("3")
 assert(not app.upcomingBreak(3))
 timer.callback()
 assert(app.mix and not app.track.isBreak and app.db.station~=3)
 cmd("power")
 app.setSolo("standby")
 cmd("3")
 assert(not app.upcomingBreak(3))
 timer.callback()
 assert(not app.on)
 app.setSolo("loop")
 cmd("3")
 cmd("sleep end")
 timer.callback()
 assert(not app.on)
 breaks.set(nil,"three")
end
do
 cmd("4")
 local held=timer
 cmd("breaks 8")
 programRows[4].scripts.OnEnter()
 assert(table.concat(GameTooltip.lines," "):find("Night Rounds • Chapter 4"))
 programRows[4].scripts.OnClick(nil,"RightButton")
 assert(programRows[1].item==app.stories[6] and timer==held)
 programRows[1].scripts.OnClick(nil,"RightButton")
 programRows[4].scripts.OnClick()
 assert(held.canceled and app.story.number==6 and app.story.index==4)
 cmd("power")
 cmd("breaks 8")
 programRows[1].scripts.OnClick(nil,"RightButton")
 assert(programRows[1].detail.text=="Resume 4/4")
 programRows[1].scripts.OnClick()
 assert(app.story.index==4 and app.story.catalog==app.stories)
 timer.callback()
 assert(not app.on and not app.storyBookmark(6))
 cmd("breaks 1")
 for _,row in ipairs(programRows) do
  if row:IsShown() and row.item.title=="Bay News • Every Copper" then row.scripts.OnClick(nil,"RightButton") break end
 end
 assert(programRows[1].item==app.stories[2])
 cmd("stories")
 assert(programRows[1].item==app.stories[1] and nav[3]:IsShown())
 stationGuide:Hide()
 cmd("guide")
 guideRows[3].scripts.OnClick(nil,"RightButton")
 programRows[1].scripts.OnClick(nil,"RightButton")
 assert(programRows[1].index==9 and programRows[1].item==app.stories[9])
 back.scripts.OnClick()
 assert(programRows[1].item==app.stations[3].tracks[1])
end
do
 attempts={}
 stationGuide:Hide()
 for n=1,16 do cmd("shows "..n) end
 local recent=app.recentPrograms()
 cmd("back")
 assert(not app.previousSong() and app.track==actualEpisodes[16])
 assert(#recent==16 and recent[1].item==actualEpisodes[16] and recent[16].item==actualEpisodes[1])
 local held=timer
 shiftDown=true
 login.scripts.OnClick(login,"LeftButton")
 shiftDown=nil
 assert(nav[3].text=="Refresh" and programRows[1].slot==recent[1])
 nav[2].scripts.OnClick()
 assert(programRows[8].item==actualEpisodes[1])
 programRows[8].scripts.OnClick(nil,"RightButton")
 assert(programRows[1].item==actualEpisodes[1] and not nav[3]:IsShown())
 back.scripts.OnClick()
 assert(programRows[8].item==actualEpisodes[1] and nav[3].text=="Refresh")
 assert(timer==held and not held.canceled)
 held.callback()
 assert(app.recentPrograms()[1].item==actualEpisodes[17])
 assert(programRows[1].item==actualEpisodes[8] and programRows[8].item==actualEpisodes[1])
 nav[3].scripts.OnClick()
 assert(programRows[1].item==actualEpisodes[17] and programRows[2].item==actualEpisodes[16])
 programRows[2].scripts.OnClick()
 assert(app.track==actualEpisodes[16] and not stationGuide:IsShown())
 cmd("breaks 1 5")
 cmd("breaks 4 2")
 recent=app.recentPrograms()
 assert(recent[1].id==4 and recent[2].item==actualEpisodes[16] and #recent==16)
 assert(recent[16].item==actualEpisodes[3])
 local last=app.db.lastBreak[4]
 cmd("history")
 programRows[1].scripts.OnClick(nil,"RightButton")
 assert(programRows[1].item==app.stories[2])
 back.scripts.OnClick()
 assert(programRows[1].slot==recent[1])
 programRows[1].scripts.OnClick()
 assert(app.track==app.stations[4].breaks[2] and app.db.lastBreak[4]==last)
 cmd("dj always")
 app.db.altNext[only.path]=true
 cmd("3")
 local link=app.recentPrograms()[1]
 assert(link.version==only.alternate and link.item==only)
 timer.callback()
 assert(app.track==only.clean and app.recentPrograms()[1]==link)
 cmd("dj off")
 cmd("stories 6 2")
 assert(app.recentPrograms()[1].item==app.stories[6].chapters[2].item)
 cmd("mini")
 shiftDown=true
 displays[2].scripts.OnClick(nil,"LeftButton")
 shiftDown=nil
 assert(WoWFMPanel:IsShown() and stationGuide:IsShown() and programRows[2].slot==link)
 programRows[2].scripts.OnEnter()
 assert(GameTooltip.lines[1]==link.version.artist and GameTooltip.lines[3]:find("Alternate DJ intro"))
 held=timer
 unavailable[link.version.path]=true
 programRows[2].scripts.OnClick()
 assert(stationGuide:IsShown() and held==timer and not held.canceled and app.story.index==2)
 assert(app.recentPrograms()[2]==link)
 unavailable={}
 programRows[2].scripts.OnClick()
 assert(held.canceled and not app.story and app.storyBookmark(6)==2 and app.track==only.alternate)
 timer.callback()
 assert(app.track==only.clean and app.recentPrograms()[1].version==only.alternate)
 held=timer
 cmd("recent")
 assert(timer==held and programRows[1].slot.version==only.alternate)
 programRows[1].scripts.OnClick()
 assert(held.canceled and app.track==only.alternate)
 cmd("power")
 assert(not app.db.recent and #app.recentPrograms()==16)
 assert(app.previousSong().version==only.alternate)
 cmd("back")
 timer.callback()
 assert(app.track==only.clean and app.previousSong()==nil)
 cmd("shows 1")
 cmd("breaks 4 2")
 cmd("recent")
 nav[3].scripts.OnEnter(nav[3])
 assert(app.previousSong().version==only.alternate)
 held=timer
 unavailable[only.alternate.path]=true
 cmd("back")
 assert(timer==held and not held.canceled and stationGuide:IsShown())
 unavailable={}
 shiftDown=true
 nav[3].scripts.OnClick()
 shiftDown=nil
 assert(app.track==only.alternate and not stationGuide:IsShown() and held.canceled)
 cmd("power")
end
do
 local function ctrl(row)
  ctrlDown=true
  row.scripts.OnClick(row,"LeftButton")
  ctrlDown=nil
 end
 cmd("favorites")
 assert(not programRows[1]:IsShown() and nav[3].text=="Recent")
 nav[3].scripts.OnClick()
 local song=app.stations[3].tracks[1]
 assert(programRows[1].slot.version==song.alternate)
 ctrl(programRows[1])
 assert(programRows[1].saved:IsShown() and app.db.favorites[1].mix=="alternate")
 local held=timer
 cmd("breaks 7")
 ctrl(programRows[4])
 cmd("shows")
 for i=1,8 do ctrl(programRows[i]) end
 assert(timer==held)
 ctrl(login)
 assert(#app.favoritePrograms()==10 and nav[2]:IsShown())
 programRows[1].scripts.OnClick(nil,"RightButton")
 back.scripts.OnClick()
 assert(nav[3].text=="Recent")
 nav[2].scripts.OnClick()
 assert(programRows[1].item==app.stations[7].breaks[4] and programRows[2].slot.version==song.alternate)
 ctrl(programRows[1])
 assert(programRows[1].item==song)
 ctrl(programRows[1])
 assert(not nav[1]:IsShown() and #app.favoritePrograms()==8 and timer==held)
 local restored=app.db.favorites
 app.db.favorites={{id=3,spot=false,title=song.title,mix="clean"},{id=100},false}
 song.clean.title=nil
 ctrl(displays[1])
 assert(programRows[1].slot.version==song.clean and not programRows[2]:IsShown())
 programRows[1].scripts.OnClick(nil,"LeftButton")
 assert(held.canceled and app.track==song.clean and app.track.title==song.title)
 app.db.favorites=restored
 cmd("favorites")
 local episode=programRows[1].item
 programRows[1].scripts.OnClick(nil,"LeftButton")
 assert(app.track==episode and app.db.station==4)
 held=timer
 ctrlDown=true
 displays[2].scripts.OnClick(nil,"RightButton")
 assert(not app.favoriteIndex(4,episode) and timer==held and not held.canceled)
 displays[1].scripts.OnClick(nil,"RightButton")
 assert(app.favoriteIndex(4,episode)==1 and timer==held and app.track==episode)
 ctrlDown=nil
 cmd("power")
end
do
 local watch,live,calls,fail,last=nil,{},0,false
 C_Timer.NewTicker=function(delay,fn)
  assert(delay==.5 and (not watch or watch.canceled))
  watch={pulse=fn,Cancel=function(self) self.canceled=true end}
  return watch
 end
 C_Sound={IsPlaying=function(h) return live[h]==true end}
 function PlaySoundFile(path,channel)
  assert(channel=="Master")
  calls=calls+1
  if fail then return false end
  live[calls],last=true,path
  return true,calls
 end
 function StopSound(h) live[h]=nil end
 local function pulse(dt)
  uptime=uptime+(dt or .5)
  assert(not watch.canceled)
  watch.pulse()
 end
 cmd("dj off")
 cmd("1")
 WoWFMPanel:Hide()
 local old=timer
 local song=app.track
 pulse(15)
 assert(calls==1)
 -- Repeated negative readings throughout Alt-Tab must not rewind a song.
 live[1]=nil
 local cursorBefore=app.db.lastPlayed[1]
 for i=1,60 do pulse() end
 live[1]=true
 pulse()
 assert(calls==1 and timer==old and not old.canceled and app.elapsed()==45.5)
 assert(app.track==song and app.db.lastPlayed[1]==cursorBefore)
 app.db.restartLostAudio=true
 live[1]=nil
 pulse()
 live[1]=true
 pulse()
 assert(calls==1 and timer==old)
 live[1]=nil
 pulse()
 pulse()
 assert(calls==2 and last==song.path and old.canceled and timer.seconds==song.seconds)
 assert(app.db.station==1 and app.track==song and app.elapsed()==0 and not WoWFMPanel:IsShown())
 old.callback()
 assert(calls==2)
 pulse(5)
 app.startMix()
 local mix,entry=app.mix,app.recentPrograms()[1]
 local cursor=mix.cursor
 live[2]=nil
 fail=true
 pulse()
 pulse()
 assert(calls==3 and app.track==song)
 pulse()
 assert(calls==3)
 fail=false
 pulse(2)
 assert(calls==4 and live[4] and app.mix==mix and mix.cursor==cursor and app.recentPrograms()[1]==entry)
 pulse(song.seconds-.25)
 live[4]=nil
 pulse(.05)
 pulse(.05)
 assert(calls==4)
 cmd("power")
 assert(watch.canceled)
 watch.pulse()
 assert(not app.on and calls==4)
 cmd("dj always")
 cmd("stories 9 2")
 local story,chapter=app.story,app.track
 assert(chapter.clean)
 local hold=timer
 if chapter.split then
  uptime=uptime+chapter.intro
  -- Exercise a compact recovery after the actual handoff in test_compact.
  cmd("resume")
  assert(hold.canceled)
 else
  app.setSleep("end")
  live[calls]=nil
  pulse(chapter.intro+12)
  pulse()
  assert(last==chapter.clean.path and timer.seconds==chapter.clean.seconds)
  assert(app.sleep=="end" and hold.canceled)
  timer.callback()
  assert(not app.on)
 end
 if app.on then assert(app.story==story) cmd("power") end
 cmd("shows 1")
 old=timer
 local show=app.track
 live[calls]=nil
 pulse(10)
 pulse()
 assert(old.canceled and app.track==show and app.db.station==4 and last==show.path)
 local before=calls
 cmd("resume")
 assert(calls==before+1 and last==show.path and app.track==show)
 cmd("power")
 assert(watch.canceled and not next(live))
 app.db.restartLostAudio=nil
 print("Alt-Tab continuity and optional audio recovery passed for hidden receiver, retries, mix, story, sleep and talk")
end
""")
lua.execute("""
local cmd=SlashCmdList.WOWFM
app.db.favorites={}
app.db.dj="off"
local fail=false
function PlaySoundFile(path) return not fail,42 end
function StopSound() end
C_Sound=nil
cmd("mix")
local held,old,session=app.track,timer,app.mix
cmd("guide")
assert(findButton:IsShown() and queueButton:IsShown())
findButton.scripts.OnClick()
assert(findBox:IsShown() and findBox.focus and nav[3].text=="All types")
findBox.hint.maxChars=10
stationGuide.Refresh()
assert(findBox.hint.text=="Search" and findBox.hint.width==findBox.width-9)
findBox.hint.maxChars=nil
stationGuide.Refresh()
assert(findBox.hint.text=="Title, artist, station")
local function typeQuery(q)
 findBox:SetText(q)
 findBox.scripts.OnTextChanged(findBox,true)
end
typeQuery("tAnK    moms")
local row=programRows[1]
assert(row.title.text=="My Mom's the Tank" and not programRows[2]:IsShown())
do
 local source=row.item
 local original=source.title
 source.title="She Can Heal You Now (Studio)"
 row.title.maxChars=19
 UIParent:SetSize(1280,720)
 centerX,centerY=640,360
 stationGuide.scripts.OnEvent()
 assert(stationGuide.height==220 and row.title.text=="She Can … (Studio)")
 assert(not row.title:IsTruncated() and row.detail.point[5]==-8)
 row.scripts.OnEnter()
 assert(GameTooltip.text==source.title)
 row.scripts.OnLeave()
 centerY=150
 stationGuide.scripts.OnEvent()
 assert(stationGuide.height==288 and row.wrapped)
 assert(row.title.text:gsub("\\n"," ")==source.title and row.detail.point[5]==-15)
 source.title=string.rep("é",35).."É"
 stationGuide.Refresh()
 assert(not row.wrapped and not row.title:IsTruncated())
 assert(row.title.text:match("é…é") and row.title.text:match("É$"))
 assert(row.time.point[5]==-8 and row.detail.point[5]==-8)
 source.title=original
 row.title.maxChars=nil
 stationGuide.Refresh()
 assert(row.title.text==original)
end
assert(row.slot.id==2 and row.slot.version==row.item)
ctrlDown=true
row.scripts.OnClick(row,"LeftButton")
assert(row.saved:IsShown() and #app.favoritePrograms()==1)
ctrlDown=nil
typeQuery("xxxzzz")
assert(not row:IsShown() and not nav[2]:IsShown())
findBox.scripts.OnEscapePressed(findBox)
assert(findBox.text=="" and findBox.focus and nav[2]:IsShown())
nav[2].scripts.OnClick()
assert(row.index==9)
typeQuery("auction wear")
assert(row.index==1 and row.item.episode=="Slight Wear")
row.scripts.OnClick(row,"RightButton")
assert(not findBox:IsShown() and not findBox.focus)
back.scripts.OnClick()
assert(findBox:IsShown() and findBox.text=="auction wear" and row.item.episode=="Slight Wear")
nav[3].scripts.OnClick()
assert(nav[3].text=="Songs" and not row:IsShown())
nav[3].scripts.OnClick()
assert(nav[3].text=="Shows" and row:IsShown())
nav[3].scripts.OnClick()
typeQuery("both left")
assert(nav[3].text=="Breaks" and row.item.isBreak and row.slot.id==5)
nav[3].scripts.OnClick()
assert(nav[3].text=="Lines")
typeQuery("hair pinned HIGH")
assert(row.item.title=="Going Twice" and row.slot.quote:find("Lympkin"))
row.scripts.OnEnter()
assert(table.concat(GameTooltip.lines," "):find("hair pinned high"))
row.scripts.OnLeave()
cmd("heard somebody ate the apple")
assert(row.item.episode=="Valued Customers" and row.slot.quote=="Penny · Somebody ate the apple.")
typeQuery("fighting a crab")
assert(row.item==app.stations[1].breaks[10] and not programRows[2]:IsShown())
assert(row.slot.quote:find("Penny"))
typeQuery("professional acquaintance")
assert(row.item==app.stations[3].breaks[5] and row.slot.quote:find("Grizzle"))
typeQuery("little yellow flag")
assert(row.item==app.stations[3].breaks[6] and row.slot.quote:find("Penny"))
typeQuery("doesnt exist 1234")
assert(not row:IsShown())
cmd("heard")
local linesCount=0
repeat
 for _,r in ipairs(programRows) do
  if r:IsShown() then
   assert(not r.slot.quote)
   linesCount=linesCount+1
  end
 end
 if not nav[2]:IsShown() then break end
 nav[2].scripts.OnClick()
until false
assert(linesCount==166 and app.mix==session and held==app.track and timer==old and not old.canceled)
nav[3].scripts.OnClick()
assert(nav[3].text=="All types")

cmd("songs")
local count,previous=0,""
repeat
 for _,r in ipairs(programRows) do
  if r:IsShown() then
   assert(not r.item.episode and not r.item.isBreak and r.item.title:lower()>=previous)
   count,previous=count+1,r.item.title:lower()
  end
 end
 if not nav[2]:IsShown() then break end
 nav[2].scripts.OnClick()
until false
assert(count==114)
for id=1,8 do
 local station=app.stations[id]
 for _,item in ipairs(station.tracks) do
  if not item.episode then
   assert(item.artist and item.artist~="",item.title)
   if item.clean then assert(item.clean.artist==item.artist and item.alternate.artist==item.artist) end
   typeQuery(item.artist)
   local matched=false
   for _,r in ipairs(programRows) do
    if r:IsShown() and r.item==item then matched=true end
   end
   assert(matched,item.title)
  end
 end
end
typeQuery("GLASS 107.9")
assert(row.item.artist=="Cora Glass" and programRows[2].item.artist=="Cora Glass" and not programRows[3]:IsShown())
row.detail.maxChars=11
typeQuery("Guests Fusewire")
assert(not row.detail:IsTruncated() and row.item.title=="Nobody Move")
row.scripts.OnEnter()
assert(GameTooltip.lines[1]=="Pip Fusewire & the House Guests")
row.scripts.OnLeave()
row.detail.maxChars=nil
assert(app.mix==session and held==app.track and timer==old and not old.canceled)
cmd("find 106.7 mom’s")
assert(not findBox.focus and row.saved:IsShown())
fail=true
row.scripts.OnClick(row,"LeftButton")
assert(app.mix==session and held==app.track and timer==old and not old.canceled)
fail=false
cmd("songs twice")
assert(row.item.title=="Going Twice")
row.scripts.OnClick(row,"LeftButton")
assert(not app.mix and app.db.station==2 and app.track.title=="Going Twice")
assert(not stationGuide:IsShown() and not findBox.focus)
cmd("find")
findBox.scripts.OnEscapePressed(findBox)
assert(not findBox:IsShown() and findButton:IsShown())
cmd("favorites")
assert(row.item.title=="My Mom's the Tank" and not findBox:IsShown())
cmd("power")
print("Find passed across all songs, live filters, series, favorites and safe requests")
do
 local song=app.stations[2].tracks[7]
 local episode=app.stations[4].tracks[21]
 assert(song.title=="She Can Heal You Now")
 for _,version in ipairs({song,song.clean,song.alternate}) do
  assert(app.replay({id=2,item=song,version=version}))
  local current=timer
  shiftDown=true
  displays[1].scripts.OnClick(nil,"RightButton")
  shiftDown=nil
  assert(app.followUp and app.followUp.number==14 and app.track==version)
  cmd("follow")
  assert(not app.followUp and timer==current and not current.canceled)
  cmd("follow")
  if version.follow then
   timer.callback()
   assert(app.track==song.clean and app.followUp)
  end
  timer.callback()
  assert(app.track==episode and not app.followUp and app.story.index==2)
  assert(app.story.lengths[1]==version.seconds)
  current.callback()
  assert(app.track==episode)
  timer.callback()
  assert(not app.on and app.db.station==2)
 end
 cmd("shows 10")
 local held=timer
 cmd("follow")
 assert(stationGuide:IsShown() and programRows[1].index==2 and programRows[2].index==13)
 assert(not programRows[3]:IsShown() and not app.followUp and held==timer)
 programRows[2].scripts.OnClick(nil,"LeftButton")
 assert(app.followUp.number==13 and held==timer)
 cmd("next")
 assert(app.story.index==3 and app.track==app.stations[4].tracks[12])
 cmd("power")
 app.tune(2,true,7)
 cmd("follow")
 app.setSleep("end")
 assert(not app.followUp and not app.followChapter(14))
 timer.callback()
 assert(not app.on)
 app.tune(2,true,7)
 cmd("follow")
 cmd("1")
 assert(not app.followUp and app.db.station==1)
 cmd("power")
 print("Follow passed original, clean, alternate, multiple stories, end timer and retune")
end
do
 local cmd=SlashCmdList.WOWFM
 cmd("studio")
 cmd("guide")
 stationGuide:Hide()
 assert(WoWFMDrawer:IsShown())
 -- The dial's needle sits on each station's frequency along its band.
 for id=1,8 do
  local st=app.stations[id]
  app.tune(id,true,1)
  local scale=app.bands[st.band]
  local want=34+18+(385-36)*(st.frequency-scale.low)/(5*scale.step)
  assert(math.abs(WoWFMStudio.dialX()-want)<1)
 end
 local ids={7167,3047,5444,7053,1291,5487,7028,7632}
 local bars={}
 for _,b in ipairs(studioBars) do if math.abs(b.width-(385/50-2))<.001 then bars[#bars+1]=b end end
 assert(#bars==50)
 for id=1,8 do
  local s=app.stations[id]
  app.tune(id,true,1)
  assert(lastPortrait==ids[id])
  for _,list in ipairs({s.tracks,s.breaks}) do
   for _,item in ipairs(list) do
    local env=app.stations[app.db.station].levels[item.title]
    assert(env and math.abs(#env[1]/12-(item.intro or item.seconds))<.1)
    if item.clean then
     assert(math.abs(#env[2]/12-item.clean.seconds)<.1 and math.abs(#env[3]/12-item.lead.seconds)<.1)
    end
   end
  end
 end
 local active=timer
 local function heights()
  local list={}
  for n,b in ipairs(bars) do list[n]=b.height end
  return table.concat(list,",")
 end
 app.db.hideProgress=false
 app.refresh()
 local before=heights()
 uptime=uptime+25
 WoWFMStudio.scripts.OnUpdate(WoWFMStudio,.1)
 assert(heights()~=before and timer==active and bars[25].visible)
 cmd("classic")
 assert(timer==active and not active.canceled)
 cmd("studio")
 cmd("power")
 assert(not bars[25].visible)
 cmd("classic")
 print("Studio passed all portraits, audio envelopes, skin changes and clock animation")
end
""")
lua.execute("""
do
 local cmd=SlashCmdList.WOWFM
 local prefs=app.settings._optionsTables["WoWFM-display"].func().args
 local oldOrder=app.db.frequencyOrder
 app.db.frequencyOrder=false
 assert(prefs.hideNowPlaying.get())
 cmd("mini")
 app.tune(7,true,1)
 local key=WoWFMCompactStation
 assert(key.point[4]+key.width/2 < miniLabels[1].point[4]-miniLabels[1].width/2)
 key.scripts.OnClick(key,"LeftButton")
 assert(app.db.station==8 and WoWFMCompact:IsShown())
 key.scripts.OnClick(key,"RightButton")
 assert(app.db.station==7)
 WoWFMCompact:Hide()
 app.tune(6,true,#app.stations[6].tracks)
 local n=WoWFMNowPlaying
 assert(n:IsShown() and n.mouse==false and n.alpha==0)
 assert(n.title.text=="Hold It Low" and n.artist.text=="Caleb Ashgrove")
 assert(n.station.text:find("Spiritwalker Radio") and n.icon.texture==app.stations[6].logo)
 local held=timer
 n.scripts.OnUpdate(n,.25)
 app.refresh()
 assert(n.age==.25 and n.alpha==1 and timer==held)
 n.scripts.OnUpdate(n,4.5)
 assert(n.alpha>0 and n.alpha<1)
 n.scripts.OnUpdate(n,.3)
 app.refresh()
 assert(not n:IsShown() and not held.canceled)
 app.tune(4,true,1)
 assert(n:IsShown() and n.title.text==app.track.episode)
 prefs.hideNowPlaying.set(nil,false)
 assert(not n:IsShown() and not prefs.hideNowPlaying.get())
 app.tune(1,true,1)
 assert(not n:IsShown())
 prefs.hideNowPlaying.set(nil,true)
 assert(not n:IsShown())
 assert(app.playBreak(1,1))
 assert(not n:IsShown())
 app.tune(2,true,1)
 assert(n:IsShown())
 cmd("mini")
 assert(not n:IsShown())
 app.tune(1,false)
 app.db.frequencyOrder=oldOrder
 cmd("classic")
 print("Compact tuning, hidden notices, metadata, fade, opt-out and break suppression passed")
end
local v=WoWFMVolume
levels.Sound_EnableSoundWhenGameIsInBG="0"
assert(changes==0 and not v.enabled)
assert(volumeBar.point[4]==256 and volumeBar.point[5]==-229 and volumeBar.height==16)
local route,loops,stops=nil,0,0
function PlayMusic(file)
 assert(file:find('Silence.ogg',1,true) and levels.Sound_EnableMusic=="1")
 loops=loops+1
 return true
end
function StopMusic() stops=stops+1 end
function PlaySoundFile(_,channel) route=channel return true,42 end
volumeBar.scripts.OnShow()
assert(v.percent==34 and changes==0)
v:SetValue(56)
assert(v.percent==56 and changes==0 and app.db.radioVolume==.56)
app.tune(1,true,1)
local before,playing=timer,app.track
assert(route=="Music" and playing and levels.Sound_MusicVolume=="0.56" and loops==1)
assert(levels.Sound_EnableSoundWhenGameIsInBG=="1")
app.db.noBackground=true
app.applyBackground()
assert(levels.Sound_EnableSoundWhenGameIsInBG=="0")
app.db.noBackground=nil
app.applyBackground()
assert(levels.Sound_EnableSoundWhenGameIsInBG=="1" and timer==before)
v.scripts.OnMouseWheel(v,-1)
assert(v.percent==51 and levels.Sound_MusicVolume=="0.51" and timer==before and app.track==playing)
v:SetValue(0)
assert(v.percent==0 and levels.Sound_MusicVolume=="0")
v.scripts.OnMouseWheel(v,-1)
assert(changes==7)
app.tune(4,true,1)
assert(route=="Music" and loops==1 and stops==0)
v:SetValue(65)
app.tune(4,false)
assert(levels.Sound_MasterVolume=="0.72" and levels.Sound_MusicVolume=="0.34")
assert(levels.Sound_EnableMusic=="0" and stops==1 and v.percent==65)
assert(levels.Sound_EnableSoundWhenGameIsInBG=="0")
levels.Sound_EnableSoundWhenGameIsInBG="1"
levels.Sound_EnableMusic="1"
levels.Sound_MusicVolume="0.888"
app.tune(1,true,1)
assert(loops==2 and levels.Sound_MusicVolume=="0.65")
v.scripts.OnMouseWheel(v,10)
assert(v.percent==100 and levels.Sound_MusicVolume=="1")
volumeBar.scripts.OnEvent(volumeBar,"PLAYER_LOGOUT")
assert(levels.Sound_MusicVolume=="0.888" and levels.Sound_EnableMusic=="1" and stops==2)
assert(levels.Sound_EnableSoundWhenGameIsInBG=="1")
levels.Sound_EnableSoundWhenGameIsInBG="0"
app.tune(1,false)
function PlaySoundFile() return false end
assert(not app.playBreak(1,1))
assert(loops==3 and stops==3 and levels.Sound_MusicVolume=="0.888")
assert(levels.Sound_EnableSoundWhenGameIsInBG=="0")
function PlayMusic() return false end
assert(not app.playBreak(1,1))
assert(stops==3 and levels.Sound_MusicVolume=="0.888" and levels.Sound_MasterVolume=="0.72")
print("Volume passed for standby, zero, wheel, failed routes, station changes, restoration and logout")
""")
lua.execute("""
-- Real 3024 x 1964 Forever diagnostic. Geometry below emulates the client
-- frame API and native screen clamp, not the addon's choice of snap edge.
local cmd,bar,readout=SlashCmdList.WOWFM,WoWFMCompact,displays[2]
cmd("studio")
cmd("")
local width,height=3024,1964
local scale=0.63999998569489
local parentW,parentH=1847.6578369141,1160.8961181641
local leftEnd,rightStart,cutout=1327,1697,64
local mx,my=0,0
local function near(a,b)
 assert(math.abs(a-b)<.001,a.." vs "..b)
end
function GetPhysicalScreenSize() return width,height end
function GetCursorPosition() return mx,my end
PixelUtil={GetPixelToUIUnitFactor=function() return 768/height end}
C_UI={
 DoesAnyDisplayHaveNotch=function() return true end,
 ShouldUIParentAvoidNotch=function() return true end,
 GetTopLeftNotchSafeRegion=function() return 0,leftEnd,0,cutout end,
 GetTopRightNotchSafeRegion=function() return rightStart,width,0,cutout end,
}
UIParent:SetScale(scale)
UIParent:SetSize(parentW,parentH)
function UIParent:GetRect() return 0,0,self.width,self.height end
function UIParent:GetTop() return self.height end
function UIParent:GetCenter() return self.width/2,self.height/2 end
local pixel=parentW/width
near(768/height/scale,pixel)
near(parentH/pixel,1900)
near(height*pixel,1200)
for _,f in ipairs({bar,WoWFMPanel}) do
 assert(f.clamped==true)
 function f:GetEffectiveScale() return scale*self:GetScale() end
 function f:GetCenter() return self.x,self.y end
 function f:GetTop() return self.y+self.height/2 end
 function f:StartMoving() self.native=true end
 function f:StopMovingOrSizing() self.native=false end
 function f:SetPoint(p,parent,anchor,dx,dy)
  assert(p=="CENTER" and parent==UIParent)
  local cx,cy=parent:GetCenter()
  if anchor=="BOTTOMLEFT" then cx,cy=0,0 else assert(anchor=="CENTER") end
  local s=self:GetScale()
  self.x=math.max(self.width/2,math.min((cx/s)+dx,parentW/s-self.width/2))
  self.y=math.max(self.height/2,math.min((cy/s)+dy,height*pixel/s-self.height/2))
 end
end
local bracket
for _,t in ipairs(trim) do
 local a=t.anchors.TOPLEFT
 if a and a[2]==bar and t.width==65*.75 then bracket=t end
end
assert(bracket and readout:GetParent()==bar)
local function check(gap,hung,open)
 near(height-bar:GetTop()*bar:GetScale()/pixel,gap)
 assert(bracket.visible==hung,"wrong hanging trim at gap "..gap)
 assert(bar:IsShown() and WoWFMDrawer:IsShown()==open)
end
local function place(px,gap,s,open)
 if bar:IsShown() then cmd("") end
 app.db.x=px*pixel-parentW/2
 app.db.y=(height-gap)*pixel-48*s-parentH/2
 app.db.compact=not open
 app.setScale(s)
 cmd("")
end
local function start(handle)
 mx,my=bar.x*bar:GetEffectiveScale(),bar.y*bar:GetEffectiveScale()
 captureDrag=true
 handle.scripts.OnDragStart(handle)
 captureDrag=nil
end
local function point(x,gap)
 mx=x*768/height
 my=(height-gap)*768/height-48*bar:GetEffectiveScale()
end
local function stop(handle)
 handle.scripts.OnDragStop(handle)
 assert(not dragDriver.scripts.OnUpdate)
end
local function reopen()
 cmd("")
 assert(not bar:IsShown() and not WoWFMDrawer:IsShown())
 cmd("")
end
for _,s in ipairs({.5,1,1.5}) do
 for _,open in ipairs({true,false}) do
  local handle=open and WoWFMStudio or readout
  local half=453*s/2/pixel
  place(half+10,64,s,open)
  check(64,false,open) -- keep the old position without floating brackets
  start(handle)
  point(half+10,0)
  stop(handle) -- no intervening tick
  check(0,true,open)
  local savedX,savedY=app.db.x,app.db.y
  reopen()
  check(0,true,open)
  assert(savedX==app.db.x and savedY==app.db.y)
  readout.scripts.OnClick(readout,"LeftButton")
  check(0,true,not open)
  readout.scripts.OnClick(readout,"LeftButton")
  start(handle)
  local function slide(x,gap)
   point(x,0)
   dragDriver.scripts.OnUpdate()
   near(bar.x*s/pixel,x)
   check(gap,true,open)
  end
  slide(leftEnd-half-1,0)
  slide(leftEnd-half+1,64)
  slide(width/2,64)
  slide(rightStart+half-1,64)
  slide(rightStart+half+1,0)
  stop(handle)
  reopen()
  check(0,true,open)
  start(handle)
  point(width/2,0)
  stop(handle)
  reopen()
  check(64,true,open)
  start(handle)
  point(width/2,64+32*s/pixel)
  dragDriver.scripts.OnUpdate()
  stop(handle)
  reopen()
  check(64+32*s/pixel,false,open)
 end
end
place(900,0,1,true)
local sx,sy=app.db.x,app.db.y
app.setScale(1.5)
check(64,true,true)
assert(app.db.x==sx and app.db.y==sy)
app.setScale(1)
check(0,true,true)
leftEnd,rightStart=500,2524
bar.scripts.OnEvent(bar,"DISPLAY_SIZE_CHANGED")
check(64,true,true)
leftEnd,rightStart=1327,1697
bar.scripts.OnEvent(bar,"DISPLAY_SIZE_CHANGED")
check(0,true,true)
reopen()
check(0,true,true)
local region=C_UI.GetTopRightNotchSafeRegion
C_UI.GetTopRightNotchSafeRegion=function() return 848,1512,0,32 end
bar.scripts.OnEvent(bar,"NOTCHED_DISPLAY_MODE_CHANGED")
check(64,true,true)
C_UI.GetTopRightNotchSafeRegion=region
bar.scripts.OnEvent(bar,"NOTCHED_DISPLAY_MODE_CHANGED")
check(0,true,true)
reopen()
app.db.locked=true
start(bar)
stop(bar)
assert(app.db.x==sx and app.db.y==sy)
app.db.locked=false
start(bar)
cmd("")
assert(not dragDriver.scripts.OnUpdate)
cmd("")
check(0,true,true)
-- The wider classic frame's bronze trim extends 6 units beyond each side.
place(leftEnd-259/pixel,0,1,true)
cmd("classic")
near(height-(WoWFMPanel:GetTop()+6)/pixel,64)
cmd("studio")
check(0,true,true)
C_UI=nil
parentH=height*pixel
UIParent:SetHeight(parentH)
place(width/2,150,1,false)
start(bar)
assert(bar.native)
bar.y=parentH-48-12
dragDriver.scripts.OnUpdate()
stop(bar)
reopen()
check(0,true,false)
print("Docking passed: Retina corners, notch, brackets, scales, restore, drawer, classic and native drag")
""")
lua.execute("""
do
 function GetServerTime() return 1814400100 end
 function PlaySoundFile() return true,42 end
 app.db.channel="Master"
 local key=WoWFMCompactLive
 local dial,name=unpack(miniLabels)
 assert(dial.point[4]+dial.width/2 < key.point[4]-key.width/2)
 assert(key.point[4]+key.width/2 < name.point[4]-name.width/2)
 app.tune(1,false)
 assert(not app.isLive())
 key.scripts.OnEnter(key)
 key.scripts.OnClick(key)
 assert(app.isLive() and app.track)
 local active=timer
 key.scripts.OnClick(key)
 assert(timer==active and not active.canceled)
 app.nextTrack()
 assert(not app.isLive())
 key.scripts.OnClick(key)
 assert(app.isLive())
 key.scripts.OnLeave(key)
 app.tune(1,false)
end
""")
print('Lua 5.1 smoke checks passed')
