local addon, app = ...
local host = {}
app.settings = host

-- Fonts come from BazLib's theme: the game's, DorisPP from WoW FM's own
-- copy, the client's other faces, and any SharedMedia font.
local FONTS={gameLabel="WoW default",sharedMedia=true}
local function theme() return host.Skin and host.Skin.Theme end
local function choices()
    local t=theme()
    return t and t.FontChoices(FONTS) or {game=FONTS.gameLabel}
end
-- Earlier versions saved their own names for three of the choices.
local OLD={stock="game",doris="baz",names="name"}
local function selected(key) return OLD[key] or key end
local function path(key)
    local t=theme()
    return t and t.FontPath(selected(key))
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
        section="play", key="localOnly", label="Follow shared station schedule", order=1, type="toggle",
        desc="Start the current recording immediately from the beginning. Turn off for your own rotation.",
        get=function() return not db.localOnly end,
        set=function(_,value) app.setShared(value) end,
    }
    entries[2] = {
        section="play", key="dj", label="DJ introductions during local playback", order=2, type="select",
        values={auto="Alternate with music only", always="Whenever available", off="Prefer music only"},
        get=function() return db.dj or "auto" end,
            set=function(_, value) db.dj=value app.refresh() end,
    }
    toggle("play","click","Play a sound when tuning")
    entries[#entries+1] = {
        section="play",key="channel",label="Sound channel",order=#entries+2,type="select",
        values=function() local t={} for k,c in pairs(app.CHANNELS) do t[k]=c.label end return t end,
        sorting={"Music","Master","SFX","Ambience","Dialog"},
        desc="Which of the game's sound channels the radio plays on. Changes start with the next program.",
        get=function() return app.channel() end,
        set=function(_,value) db.channel=value app.applyPreferences() end,
    }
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
        values={auto="Studio",forever="Forever radio"},
        get=function() return (db.skin or "auto")=="auto" and "auto" or "forever" end,
        set=function(_,value) db.skin=value app.applyPreferences() end,
    }
    local function fontChoice(key,label)
        entries[#entries+1]={section="display",key=key,label=label,type="select",order=#entries+2,
            values=choices,
            sorting=function() local t=theme() return t and t.FontOrder(FONTS) or {"game"} end,
            get=function() local value=selected(db[key]) return choices()[value] and value or "game" end,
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
    entries[#entries+1] = {
        section="display", key="scale", label="Size", order=#entries+2, type="slider",
        min=.5, max=1.5, step=.05, format="percent", live=true,
        desc="Scales the radio, the station guide and the now playing notice together.",
        get=function() return app.scale() end,
        set=function(_,value) app.setScale(value) end,
    }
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
    tab("play","Playback",1,"Stations follow server time. DJ, shuffle, break and repeat settings apply to local playback.")
    tab("display","Receiver",2,"Both radio sizes share a position. Left-click the minimap button to return here.")
    -- The manual. {setting:key} prints a setting's label from the spec
    -- above, so the two can't drift apart.
    host:RegisterUserGuide(addon,{
        title="WoW FM",intro="Eight radio stations from across Azeroth, with DJs, talk shows and stories. Everything plays from the addon itself.",
        pages={
            {title="Getting started",blocks={
                {type="list",items={
                    "Type **/wowfm** to show or hide the radio. **/radio** works too, unless another addon already uses it.",
                    "Pick a preset, or type **/wowfm 1** through **/wowfm 8**.",
                    "Close the radio and the broadcast keeps playing.",
                    "Click **power** to stop. Your normal game music comes back.",
                }},
                {type="table",columns={"Preset","Station","Plays"},rows={
                    {"1","Booty Bay Beats • 101.3 FM","Hip hop and R&B"},
                    {"2","Blackrock Radio • 106.7 FM","Rock and metal"},
                    {"3","Stormwind Hits • 99.1 FM","Pop and dance"},
                    {"4","Trade Chat AM • 1337 AM","Talk and comedy"},
                    {"5","The Lion's Rest • 92.5 FM","Folk and acoustic"},
                    {"6","Spiritwalker Radio • 95.7 FM","Soul and blues"},
                    {"7","Netherwave • 107.9 FM","Electronic"},
                    {"8","Graveyard Shift • 103.1 FM","Darkwave"},
                }},
                {type="note",style="tip",text="Each station remembers the last thing it played. Come back to it and the next track starts."},
            }},
            {title="The receiver",blocks={
                {type="paragraph",text="There are two looks. **Studio** is a bar with a drawer that slides down from under it, holding the host, the level meter, a tuning dial, what's up next and the presets. **Forever radio** is a classic horizontal radio. Switch with **/wowfm studio** and **/wowfm classic**, or pick one under {setting:skin}."},
                {type="h3",text="Tuning"},
                {type="list",items={
                    "Click a preset button to jump to that station.",
                    "Scroll the mouse wheel over the radio to step through stations.",
                    "On the compact radio, left-click the station icon for the next station and right-click for the previous one.",
                    "Gold marks above the scale show where the stations are.",
                }},
                {type="paragraph",text="Turn on {setting:frequencyOrder} to move up the dial from AM through FM instead of by preset number. The preset numbers stay the same."},
                {type="h3",text="The display"},
                {type="table",columns={"Click the display","What it does"},rows={
                    {"Click","Studio: slides the drawer open or shut. Classic: opens the station guide (full radio) or restores the full radio (compact)."},
                    {"Right-click","Skips to the next track, on stations with more than one."},
                    {"Shift-click","Opens Recently played."},
                    {"Ctrl-click","Opens Favorites."},
                    {"Ctrl-right-click","Saves or removes what's playing as a favorite."},
                    {"Shift-right-click","Follows the rest of a story after this program."},
                }},
                {type="list",items={
                    "Classic: the **minus** button shrinks the radio to compact mode. Click the compact display to bring the full radio back.",
                    "Point at the bar and an X appears in its corner to close it. Escape leaves it on screen.",
                    "Turn the mouse wheel over the bar's power button to change the volume.",
                    "Long titles scroll by in parts every four seconds. Hover for the whole title.",
                    "Click the dim **LIVE** light on the compact radio to rejoin the station. Red means you are following the shared schedule.",
                    "**Live** follows the shared schedule. Tune in to hear the current recording from the beginning. Listeners hear the same running order but can be at different points in a recording.",
                    "A skip moves you ahead. Select the preset again to rejoin the scheduled program. Requests, stories and Mix play locally.",
                }},
            }},
            {title="Sleep timer",blocks={
                {type="paragraph",text="Right-click **power** to cycle the timer: stop after this program, then 15, 30 or 60 minutes, then off."},
                {type="paragraph",text="For any other length, type **/wowfm sleep 45** (1 to 180 minutes). **/wowfm sleep end** stops after this program, and **/wowfm sleep off** cancels."},
            }},
            {title="The minimap button",blocks={
                {type="paragraph",text="Hover it to see what's playing, how long is left and what's next."},
                {type="table",columns={"Click","What it does"},rows={
                    {"Left-click","Shows or hides the radio."},
                    {"Middle-click","Opens the station guide."},
                    {"Shift-click","Opens Recently played."},
                    {"Ctrl-click","Opens Favorites."},
                    {"Right-click","Opens settings."},
                }},
                {type="paragraph",text="Drag it to move it around the minimap. {setting:launcherMode} can move it into the addon compartment menu, or turn it off. **/wowfm** always works."},
            }},
            {title="Station guide",blocks={
                {type="paragraph",text="Click the full radio's display, middle-click the minimap button, or type **/wowfm guide**."},
                {type="list",items={
                    "Hover a station for its full title, length and DJ intro.",
                    "Right-click a station to browse its lineup. Click a title to play it once, then the station carries on as usual.",
                    "Choose **Breaks** in a lineup for station IDs, news and dedications.",
                }},
                {type="h3",text="Finding something"},
                {type="paragraph",text="Click **Find** in the guide and type part of a title, artist or station. The filters narrow it to Songs, Shows, Breaks or Lines. **Lines** searches the words people sing and say."},
                {type="table",columns={"Command","Searches"},rows={
                    {"/wowfm find <words>","Everything, by title, artist or station."},
                    {"/wowfm songs <words>","Songs only."},
                    {"/wowfm heard <words>","A line you remember from a song or show."},
                }},
            }},
            {title="FM Mix",blocks={
                {type="paragraph",text="Mix shuffles songs from several FM stations into one stream."},
                {type="list",items={
                    "Click **Mix**, or type **/wowfm mix**, to start. Right-click the display to skip.",
                    "Click **Mix** again to stay on the station that's playing.",
                    "Right-click **Mix**, or type **/wowfm mix edit**, to pick at least two FM stations. **Play mix** saves your pick; **Back** cancels.",
                    "Click **Mix queue** in the guide, or type **/wowfm queue**, to see what's coming. Click a song to play it next.",
                    "Power off to go back to the preset you started on.",
                }},
                {type="note",style="info",text="Talk radio isn't part of the mix. Station breaks still play on their schedule."},
                {type="h3",text="When a station runs out"},
                {type="paragraph",text="Two Playback settings decide what happens at the end of an FM station: {setting:solo}, and {setting:afterPass}. Each can repeat the station, carry on into your FM Mix, or stop."},
            }},
            {title="Talk shows and stories",blocks={
                {type="paragraph",text="Trade Chat AM (preset 4) carries the talk shows."},
                {type="list",items={
                    "**/wowfm shows** lists the episodes. **/wowfm shows 9** plays episode 9 right away.",
                    "**/wowfm breaks 4** browses the station's breaks. **/wowfm breaks 4 3** plays break 3.",
                    "Right-click an episode for its series, or type **/wowfm series**. Click a series to start or resume it; right-click to pick an episode. The radio stops after the finale.",
                }},
                {type="h3",text="Stories"},
                {type="paragraph",text="Songs, shows and breaks connect into stories. Open **Stories** in Trade Chat AM, or type **/wowfm stories**."},
                {type="list",items={
                    "Click a story to start it, or resume from the start of your saved chapter. Right-click to pick any chapter.",
                    "Right-click a song or break for the stories it's in. Shift-right-click a talk episode for the same.",
                    "Shift-right-click the display, or type **/wowfm follow**, to play the rest of a story after the current program. Do it again to cancel.",
                    "Right-click the display to skip ahead a chapter.",
                }},
                {type="table",columns={"Command","What it does"},rows={
                    {"/wowfm stories 2","Starts story 2 from the beginning."},
                    {"/wowfm stories 2 5","Starts story 2 at chapter 5."},
                    {"/wowfm resume 2","Goes back to your saved chapter of story 2."},
                    {"/wowfm series 3 2","Plays episode 2 of series 3."},
                }},
                {type="paragraph",text="Finishing a story clears its bookmark. Turn on {setting:storyClock} for chapter marks and a clock that covers the whole story. During a DJ intro, the clock counts down to the song."},
                {type="note",style="tip",text="New here? Try **/wowfm stories 16** for Biscuit and the Tram."},
            }},
            {title="Recently played and favorites",blocks={
                {type="list",items={
                    "Shift-click the display or the minimap button for **Recently played**. Click a title to hear the same version again.",
                    "Shift-click **Refresh**, or type **/wowfm back**, to replay the previous song.",
                    "Ctrl-click a program in the guide to save or remove it. Ctrl-click the display or minimap button to open **Favorites**.",
                }},
                {type="note",style="info",text="Recently played keeps the last 16 programs until you reload. Save from Recently played to keep the exact DJ version you heard."},
            }},
            {title="Settings",blocks={
                {type="paragraph",text="Type **/wowfm settings** or left-click the minimap button. There are two tabs."},
                {type="h3",text="Playback"},
                {type="table",columns={"Setting","What it does"},rows={
                    {"{setting:dj}","How often a DJ introduces songs. Changes start with the next song. Talk shows always have their hosts."},
                    {"{setting:localOnly}","Use the same station schedule as players with the same WoW FM library. Turn off to use your personal rotation."},
                    {"{setting:click}","A click as you change stations."},
                    {"{setting:channel}","Which of the game's sound channels the radio plays on. On Music, WoW FM borrows the channel while it plays: zone music goes quiet and the radio's volume knob is its own. On the others, the radio plays alongside the game's music and the knob is that channel's game volume. Changes start with the next program."},
                    {"{setting:noBackground}","Keeps all game sound on when you switch windows while the radio plays. Turn off to use your usual background sound setting."},
                    {"{setting:restartLostAudio}","Restarts the recording if your sound device drops out. It may replay part of a song after Alt-Tab."},
                    {"{setting:noShuffle}","Shuffles songs and breaks on each station."},
                    {"{setting:breakRate}","A break after every 1, 2, 3 or 5 programs, or Off. Changing it restarts the count."},
                    {"{setting:noWheel}","Lets the mouse wheel change stations."},
                    {"{setting:frequencyOrder}","Tunes by dial position instead of preset number."},
                    {"{setting:solo}","Repeat, continue into FM Mix, or stop after the song."},
                    {"{setting:afterPass}","Repeat, continue into FM Mix, or stop before repeating."},
                }},
                {type="h3",text="Receiver"},
                {type="table",columns={"Setting","What it does"},rows={
                    {"{setting:skin}","Studio, or the classic Forever radio."},
                    {"{setting:headingFont} / {setting:bodyFont}","Fonts for titles and other text. DorisPP, the game's fonts and any SharedMedia fonts are listed."},
                    {"{setting:launcherMode}","Minimap button, addon compartment menu, or off."},
                    {"{setting:hideNowPlaying}","A small notice with the current program while the radio is hidden."},
                    {"{setting:locked}","Stops the radio from being dragged."},
                    {"{setting:hideProgress}","The progress bar for the current program."},
                    {"{setting:timeLeft}","Counts down instead of up."},
                    {"{setting:storyClock}","Chapter marks and a clock for the whole story or series."},
                    {"{setting:center}","Moves the radio back to the middle of the screen. Both radio sizes share one position."},
                }},
            }},
            {title="Slash commands",blocks={
                {type="table",columns={"Command","What it does"},rows={
                    {"/wowfm","Shows or hides the radio."},
                    {"/wowfm 1 to 8","Tunes to a preset."},
                    {"/wowfm power","Turns the radio on or off."},
                    {"/wowfm next","Skips to the next track."},
                    {"/wowfm studio / classic","Switches radio style."},
                    {"/wowfm mini","Opens the compact radio."},
                    {"/wowfm guide","Opens the station guide."},
                    {"/wowfm find, songs, heard <words>","Searches. See Station guide."},
                    {"/wowfm mix / mix edit / queue","FM Mix. See FM Mix."},
                    {"/wowfm shows [episode]","Trade Chat AM episodes."},
                    {"/wowfm breaks [preset] [number]","Browses or plays station breaks."},
                    {"/wowfm stories / series / follow","Stories. See Talk shows and stories."},
                    {"/wowfm resume [story]","Restarts lost sound, or resumes a story by number."},
                    {"/wowfm recent / favorites","Recently played and Favorites."},
                    {"/wowfm back","Replays the previous song."},
                    {"/wowfm sleep [minutes | end | off]","The sleep timer. Alone, it says what's set."},
                    {"/wowfm dj [auto | always | off]","Sets DJ introductions."},
                    {"/wowfm click","Turns the tuning sound on or off."},
                    {"/wowfm map","Shows or hides the minimap button."},
                    {"/wowfm reset","Moves the radio back to the middle of the screen."},
                    {"/wowfm settings","Opens settings."},
                }},
            }},
            {title="No sound?",blocks={
                {type="list",items={
                    "**No Signal** on the display: check that Master sound is on and that the addon's **Audio** folder was installed. Then pick the preset again.",
                    "Sound stopped after your audio device changed: type **/wowfm resume**.",
                }},
                {type="note",style="info",text="The program clock keeps running while you're in another window, so you come back to where the broadcast is now."},
            }},
        },
    })
end

function app.openSettings()
    host:OpenOptionsPanel(addon)
end
