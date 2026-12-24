"""Load the receiver as WoW does, then run arbitrary station addons before login."""
from pathlib import Path
from packs import packs,stock,register

harness=Path(__file__).with_name('smoke.py').read_text('utf8').split('from packs import register')[0]
def boot(names,community=False):
    env={}
    exec(harness,env)
    lua=env['lua']
    register(lua,reversed(names))
    if community:
        lua.execute(r"""
        local id=...
        assert(WoWFM_RegisterStation(id,{api=1,name="Harbor Test",dial="98.3 FM",
            tracks={{title="New Song",artist="New Artist",seconds=150,path="Interface\\AddOns\\"..id.."\\song.ogg"}}}))
        assert(not WoWFM_RegisterStation(id,{}))
        ""","IndependentRadio")
    lua.execute('version=16001; login.scripts.OnEvent(login,"PLAYER_LOGIN")')
    stations=lua.globals().app.stations
    assert len(stations)==len(names)+int(community)
    assert {s.id for s in stations.values()}==set(names)|({'IndependentRadio'} if community else set())
    if len(stations):
        lua.execute('SlashCmdList.WOWFM("guide"); assert(stationGuide:IsShown())')
        lua.execute('for i,s in ipairs(app.stations) do app.tune(i,true,1); assert(app.track and app.db.station==i) end')
    for s in stations.values():
        if s.id!="IndependentRadio":
            assert s.logo=="Interface\\AddOns\\"+s.id+"\\Logo.tga"
    if community:
        lua.execute('SlashCmdList.WOWFM("find Harbor Test"); assert(programRows[1].item.title=="New Song")')
    return lua

# A launcher update can leave the station folders beside the all-in-one receiver.
from zipfile import ZipFile
from lupa.lua51 import LuaRuntime
from packs import folder
assert len(packs)==8
legacy = LuaRuntime()
for name in packs:
    with ZipFile(folder / (name + ".zip")) as archive:
        legacy.execute(archive.read(name + "/Station.lua"), name, legacy.table())
assert legacy.globals().WoWFM_RegisterStation is None
boot([])
boot(stock).execute('assert(app.stations[3].name=="The Lion\\039s Rest"); SlashCmdList.WOWFM("shows")')
for other in sorted(set(packs)-set(stock)):
    boot((*stock,other))
    boot([other])
boot([],True)
boot(stock).execute("""
local db={station=5,favorites={{id=3},{id=5}},mixStations={[1]=true,[5]=true}}
app.restorePresets(db)
assert(db.station==3 and not db.favorites[1].id and db.favorites[2].id==3 and db.mixStations[3])
db.favorites[3]={pack="Absent",id=1}
app.restorePresets(db)
assert(not db.favorites[3].id)
""")
boot(packs,True).execute('assert(app.stations[9].id=="IndependentRadio"); stationGuide:Hide(); SlashCmdList.WOWFM("guide"); stationGuide.scripts.OnMouseWheel(nil,-1); assert(guideRows[9]:IsShown() and not guideRows[1]:IsShown())')
print("Stock, five independent optional packs and unknown community addon passed.")
