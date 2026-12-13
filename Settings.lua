local addon, app = ...
local host = {}
app.settings = host

local function media()
    return LibStub and LibStub("LibSharedMedia-3.0",true)
end
-- DorisPP from WoW FM's own copy (BazLib's settings theme), so it is
-- offered whether or not anything else registers it with SharedMedia.
local function dorisPath()
    local theme=host.Skin and host.Skin.Theme
    if not (theme and theme.FontFaces) then return nil end
    for _,face in ipairs(theme.FontFaces()) do
        if face.key=="baz" then return face.path end
    end
end
local function choices()
    local list={stock="WoW default"}
    if dorisPath() then list.doris="DorisPP" end
    if UNIT_NAME_FONT then list.names="WoW unit names" end
    local lib=media()
    if lib then
        for _,name in ipairs(lib:List("font")) do
            if not (list.doris and name:lower():gsub("%s",""):find("dorispp")) then list["lsm:"..name]=name end
        end
    end
    return list
end
local function selected(key)
    if key=="doris" then
        if dorisPath() then return "doris" end
        for id,name in pairs(choices()) do
            if name:lower():gsub("%s","")=="dorispp" then return id end
        end
        return "stock"
    end
    return key
end
local function path(key)
    key=selected(key)
    if key=="names" then return UNIT_NAME_FONT end
    if key=="doris" then return dorisPath() end
    local lib=media()
    if key and key:sub(1,4)=="lsm:" and lib then return lib:Fetch("font",key:sub(5),true) end
end
local regions={}
function app.registerFont(region,size,heading)
    local file,height,flags=region:GetFont()
    regions[region]={file=file or STANDARD_TEXT_FONT,size=size or height or 12,
        flags=flags or "",key=heading and "headingFont" or "bodyFont"}
end
function app.fontSize(region,size)
    local spec=regions[region]
    local file=spec.custom
    if file then
        local ok,loaded=pcall(region.SetFont,region,file,size,spec.flags)
        if ok and loaded then return end
    end
    region:SetFont(spec.file,size,spec.flags)
end
function app.applyFonts()
    local fonts={headingFont=path(app.db.headingFont),bodyFont=path(app.db.bodyFont)}
    for region,spec in pairs(regions) do
        spec.custom=fonts[spec.key]
        app.fontSize(region,spec.size)
    end
end

-- Install during PLAYER_LOGIN, after WoWFMDB has been restored.
function host.QueueForLogin(_,callback) callback() end

function app.installSettings()
    if host._bazSettingsVersion then return end
    local db = app.db
    app.BazSettings:Install(host, {addonName=addon, title="WoW FM"})
    local entries = {}
    local function toggle(section, key, label, inverted)
        entries[#entries+1] = {
            section=section, key=key, label=label, order=#entries+2, type="toggle",
            get=function() return (not not db[key]) ~= (not not inverted) end,
            set=function(_, value)
                db[key] = value ~= (not not inverted)
                if key=="noShuffle" then db.decks=nil end
                if key=="noBackground" then app.applyBackground() end
                app.applyPreferences()
            end,
        }
    end
    entries[1] = {
        section="play", key="dj", label="DJ introductions", order=1, type="select",
        values={auto="Alternate with music only", always="Whenever available", off="Prefer music only"},
        get=function() return db.dj or "auto" end,
            set=function(_, value) db.dj=value app.refresh() end,
    }
    toggle("play","click","Play a sound when tuning")
    toggle("play","noBackground","Keep game audio on while tabbed out during radio playback",true)
    toggle("play","restartLostAudio","Restart the recording if WoW reports audio loss")
    toggle("play","noShuffle","Shuffle local stations and breaks",true)
    entries[#entries+1] = {
        section="play",key="breakRate",label="Station breaks during local playback",order=#entries+2,type="select",
        values={off="Off",one="After every program",two="Every 2 programs",three="Every 3 programs",five="Every 5 programs"},
        get=function() return app.breakRate() end,
        set=function(_,value) app.setBreakRate(value) end,
    }
    toggle("play","noWheel","Tune with the mouse wheel",true)
    toggle("play","frequencyOrder","Tune by frequency with the knob and wheel")
    entries[#entries+1] = {
        section="play",key="solo",label="On FM stations with one song",order=#entries+2,type="select",
        values={loop="Repeat the station",mix="Continue into FM Mix",standby="Stop after the song"},
        get=function() return db.solo or "loop" end,
        set=function(_,value) app.setSolo(value) end,
    }
    entries[#entries+1] = {
        section="play",key="afterPass",label="After one pass on multi-song FM stations",order=#entries+2,type="select",
        values={loop="Repeat the station",mix="Continue into FM Mix",standby="Stop before repeating"},
        get=function() return db.afterPass or "loop" end,
        set=function(_,value) app.setAfterPass(value) end,
    }
    entries[#entries+1] = {
        section="display",key="skin",label="Radio skin",order=1,type="select",
        values={auto="Studio",forever="Forever radio",brass="Original brass",cherry="Redridge cherry",smoke="Blackrock smoke"},
        get=function() return db.skin or "auto" end,
        set=function(_,value) db.skin=value app.applyPreferences() end,
    }
    local function fontChoice(key,label)
        entries[#entries+1]={section="display",key=key,label=label,type="select",order=#entries+2,
            values=choices,
            get=function() local value=selected(db[key]) return choices()[value] and value or "stock" end,
            set=function(_,value) db[key]=value app.applyPreferences() end}
    end
    fontChoice("headingFont","Heading font")
    fontChoice("bodyFont","Text font")
    entries[#entries+1] = {section="display", key="launcherMode", label="Open WoW FM from",
        order=#entries+2, type="select", values=app.launcher.values,
        sorting={"minimap","compartment","off"}, desc=app.launcher.description,
        get=function() return app.launcher:GetMode() end,
        set=function(_,value) app.launcher:SetMode(value) end}
    toggle("display","hideNowPlaying","Show now playing when the receiver is hidden",true)
    toggle("display","locked","Lock radio position")
    toggle("display","hideProgress","Show track progress",true)
    toggle("display","timeLeft","Show time remaining instead of elapsed")
    toggle("display","storyClock","Show progress across a whole story or series")
    entries[#entries+1] = {
        section="display", key="center", type="execute", order=#entries+2, label="Center radio",
        func=app.centerRadio,
    }
    host:RegisterSettingsSpec(addon, {
        sections={play={label="Playback",order=1}, display={label="Receiver",order=2}},
        entries=entries,
    })
    host:RegisterOptionsTable(addon,{name="WoW FM",type="group",args={}})
    host:AddToSettings(addon,"WoW FM")
    local function tab(section,label,index,intro)
        local key=addon.."-"..section
        host:RegisterOptionsTable(key,function()
            return host:BuildOptionsTableFromSpec(addon,{
                name=label,only={[section]=true},intro=intro,headers=false,
            })
        end)
        host:AddToSettings(key,label,addon,index)
    end
    tab("play","Playback",1,"DJ changes begin with the next song. Talk shows always include their hosts.")
    tab("display","Receiver",2,"Both radio sizes share a position. Right-click the minimap button to return here.")
    host:RegisterUserGuide(addon,{
        title="WoW FM",intro="Eight stations from across Azeroth.",
        pages={
            {title="Tuning in",blocks={{type="list",items={
                "Use /wowfm to show or hide the radio. Closing it leaves the broadcast playing.",
                "Hover over the minimap button for the current program, time left and next broadcast. Middle-click for the station guide or right-click for settings.",
                "Use /wowfm studio for the portrait receiver or /wowfm classic for the horizontal radio. Receiver settings include heading and text fonts from SharedMedia.",
                "Click power to stop playback. Choose a preset or type /wowfm 1 through /wowfm 8 to tune in.",
                "Right-click power to stop after this program, in 15, 30 or 60 minutes, or to cancel. Use /wowfm sleep 45 for a custom timer.",
                "Gold marks above the scale show available stations. Enable frequency tuning in Playback to move up the dial from AM through FM. Preset numbers stay the same.",
                "Click the full display for the station guide. Right-click either display to skip on stations with multiple tracks.",
                "While playing, WoW FM keeps game audio on when you switch windows. This includes other game sounds. Disable the option in Playback to use your normal background setting.",
                "The program clock keeps running when you switch windows. If the sound device disconnects, /wowfm resume restarts the recording. Automatic restart is optional and may replay a song after Alt-Tab.",
                "Click Mix or use /wowfm mix to shuffle FM songs. Right-click the display to skip. Click Mix again to stay on the current station.",
                "On FM stations with one song, Playback can repeat the station, continue into your saved FM Mix or stop after the song. Leaving Mix keeps the current station until you retune. Shared broadcasts follow their schedule.",
                "Right-click Mix or use /wowfm mix edit to choose at least two FM stations. Play mix saves your selection. Back cancels. Power off to return to your starting preset.",
                "While mixing, click Mix queue in the guide or type /wowfm queue. Click a song to move it up next. Scheduled breaks still play.",
                "Choose a station break every 1, 2, 3 or 5 completed programs in Playback, or choose Off. A change restarts the count. Shared starts and Live stay at three.",
                "Right-click a station in the guide to browse its lineup. Use /wowfm shows for Trade Chat AM. Click a title to start it locally, or Back to keep listening.",
                "Shift-click either display or the minimap button for Recently played. Click a title to replay its last version locally. Shift-click Refresh or type /wowfm back to replay the previous song locally. The last 16 distinct programs are kept until reload.",
                "Ctrl-click a program in the guide to save or remove it. Ctrl-click the display or minimap button to open Favorites. Save from Recently played to keep the DJ version you heard.",
                "Choose Breaks in a lineup for station IDs, news and dedications. Use /wowfm breaks 4 to browse Trade Chat AM or /wowfm breaks 4 3 to hear The Other End.",
                "To play an episode directly, add its number. For example, /wowfm shows 9 starts Everything Else.",
                "Right-click an episode for its series, or type /wowfm series. Click a series to start or resume it. Right-click to pick an episode. The receiver stops after the finale.",
                "Right-click a song or break for related stories. Shift-right-click a talk episode. Hover over a title to see which stories include it.",
                "Shift-right-click the receiver display or use /wowfm follow to play the rest of a story after the current program. Repeat to cancel. Shared broadcasts keep their schedule.",
                "Open Stories in Trade Chat AM or type /wowfm stories. Click to start or resume from the beginning of the saved chapter. Right-click to pick any chapter. Right-click the receiver display to skip ahead.",
                "In Receiver, turn on whole-story progress for chapter marks and a clock covering the full story or series. During DJ introductions the clock counts down to the song.",
                "For story 2, /wowfm resume 2 returns to the saved chapter and /wowfm stories 2 starts over. Finishing clears that story's bookmark.",
                "Now marks the active broadcast. Next shows what starts when you tune in. Hover over a station for the full title, duration and DJ intro.",
                "The minus button switches to compact mode. Click the compact display to restore the radio.",
                "Long titles appear in sections every four seconds. Hover for the full title. In Receiver, turn on time remaining to count down the current program on either radio.",
            }}}},
            {title="Shared start (experimental)",blocks={{type="list",items={
                "Use the same addon release as your friends. During the same minute, all type /wowfm sync 4 for Trade Chat AM or substitute another preset.",
                "The radio waits for the next server minute. Everyone starts at the first track, with the same station mixes and breaks.",
                "Use Live in the guide or /wowfm liveguide to compare the next starts. Click a row to join. For Trade Chat AM you can also use /wowfm live 4. Audio stops until the next full program.",
                "Skips are disabled during the session. Choose any preset to return to your personal rotation. Use power to cancel.",
            }}}},
            {title="Reception",blocks={{type="list",items={
                "Use /wowfm settings to change DJ introductions, tuning and display preferences.",
                "Each station remembers its last title. Returning starts the next track.",
                "If you see No Signal, check Master sound and the installed Audio folder. Select the preset again to retry.",
            }}}},
        },
    })
end

function app.openSettings()
    host:OpenOptionsPanel(addon)
end
