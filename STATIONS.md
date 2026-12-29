# Creating a WoW FM station

Install the receiver. Give your addon a unique folder name, such as HarborRadio. Put HarborRadio.toc, Station.lua, Logo.tga and your recording in that folder. The receiver has no list of third-party folder names.

## HarborRadio.toc

~~~toc
## Interface: 16001
## Title: Harbor Radio
## Dependencies: WoWFM
## IconTexture: Interface\AddOns\HarborRadio\Logo.tga
Station.lua
~~~

## Station.lua

~~~lua
local id = ...
-- Older all-in-one receivers have no station registry.
if type(WoWFM_RegisterStation) ~= "function" then return end
local root = "Interface\\AddOns\\"..id.."\\"
WoWFM_RegisterStation(id, {
    api = 1,
    name = "Harbor Radio",
    dial = "98.3 FM",
    genre = "Sea shanties",
    icon = root.."Logo.tga",
    tracks = {
        {title="Last Ferry", artist="The Dockhands", path=root.."LastFerry.ogg", seconds=168.42},
    },
})
~~~

Use the actual duration in seconds for each recording. Use 88–108 FM or 500–1750 AM. FM stations participate in music mixes. The optional breaks list uses the same format as tracks. The optional icon can also be a built-in icon name. The station guide displays the logo at a larger size on hover.

Register once at file load, before PLAYER_LOGIN. Keep your folder name stable between releases so listeners keep their favorites and shared schedule. The function returns true on success or false and a reason. Use only audio and artwork you have permission to distribute.

Restart the client after adding the folder. Open /wowfm guide and search with /wowfm find Last Ferry. Scroll the guide to browse more than eight stations.

## Station size limit

Each finished WoW FM station ZIP can be at most **400 MiB (419,430,400 bytes)** including recordings, artwork, scripts and ZIP overhead. The build reports remaining space and rejects larger stations before replacing the previous ZIP. This limit applies separately to each station. The combined manual starter bundle has no 400 MiB cap.

## Building the original eight packs

Run these commands from the repository root with Python and lupa installed. Use an output directory outside the repository.

~~~sh
python ../WoWFM-Stations/.github/checks/build_stations.py ../RadioBuild
python .github/checks/build_receiver.py ../RadioBuild --starter
python .github/checks/check_candidate.py ../RadioBuild/WoWFM.zip
~~~

The receiver ZIP contains no station recordings. The starter ZIP contains the receiver and exactly three station folders. Each WoWFM_*.zip is independently installable. Keep the production inputs and StationArt out of the receiver. When changing track order, keep the story references in Reels.lua aligned with Stories.lua.

## Distribution

Publish each station ZIP as a separate project. For CurseForge, set the receiver repository's Actions variables CF_BOOTY_BAY_BEATS, CF_BLACKROCK_RADIO and CF_THE_LIONS_REST to their respective published project slugs. The tag workflow adds these three required downloads to the receiver. The other five are optional. Verify the three relations on the uploaded file and test a fresh install before announcing it.

The game loads the receiver first because station TOCs depend on WoWFM. Keep the receiver TOC independent of station packs to avoid a circular load order. Use the starter ZIP for manual installations.
