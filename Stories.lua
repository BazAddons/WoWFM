-- Generated from tools/story_reels.py
local _, app = ...
app.stories = {
    {title="The Lakeshire Letters", chapters={
        {id=4, item=app.stations[4].tracks[5]},
        {id=4, item=app.stations[4].breaks[5]},
        {id=4, item=app.stations[4].tracks[8]},
        {id=4, item=app.stations[4].breaks[3]},
        {id=5, item=app.stations[5].breaks[2]},
        {id=4, item=app.stations[4].tracks[14]},
    }},
    {title="The Missing Chair", chapters={
        {id=1, item=app.stations[1].breaks[4]},
        {id=4, item=app.stations[4].breaks[2]},
        {id=4, item=app.stations[4].tracks[9]},
        {id=4, item=app.stations[4].tracks[10]},
        {id=1, item=app.stations[1].breaks[6]},
        {id=4, item=app.stations[4].tracks[12]},
    }},
    {title="The Ratchet Caller", chapters={
        {id=4, item=app.stations[4].tracks[3]},
        {id=4, item=app.stations[4].tracks[6]},
        {id=1, item=app.stations[1].breaks[2]},
        {id=4, item=app.stations[4].tracks[10]},
    }},
    {title="The Fifth Seat", chapters={
        {id=4, item=app.stations[4].tracks[2]},
        {id=4, item=app.stations[4].tracks[4]},
        {id=4, item=app.stations[4].tracks[7]},
        {id=4, item=app.stations[4].tracks[11]},
        {id=4, item=app.stations[4].tracks[17]},
    }},
    {title="The Drum at the Lift", chapters={
        {id=6, item=app.stations[6].breaks[1]},
        {id=6, item=app.stations[6].breaks[2]},
        {id=6, item=app.stations[6].breaks[3]},
        {id=6, item=app.stations[6].breaks[4]},
    }},
    {title="Night Rounds", chapters={
        {id=8, item=app.stations[8].breaks[1]},
        {id=8, item=app.stations[8].breaks[2]},
        {id=8, item=app.stations[8].breaks[3]},
        {id=8, item=app.stations[8].breaks[4]},
    }},
    {title="The Netherwave Relay", chapters={
        {id=7, item=app.stations[7].breaks[1]},
        {id=7, item=app.stations[7].breaks[2]},
        {id=7, item=app.stations[7].breaks[3]},
        {id=4, item=app.stations[4].tracks[16]},
    }},
    {title="The Forge Band", chapters={
        {id=2, item=app.stations[2].breaks[1]},
        {id=2, item=app.stations[2].breaks[2]},
        {id=2, item=app.stations[2].breaks[3]},
        {id=2, item=app.stations[2].breaks[4]},
    }},
    {title="The Red Linen Shirt", chapters={
        {id=3, item=app.stations[3].breaks[1]},
        {id=3, item=app.stations[3].tracks[1]},
        {id=3, item=app.stations[3].breaks[2]},
    }},
    {title="Six Fishing Poles", chapters={
        {id=2, item=app.stations[2].tracks[1]},
        {id=2, item=app.stations[2].breaks[2]},
        {id=2, item=app.stations[2].breaks[3]},
    }},
    {title="The Night Shift", chapters={
        {id=4, item=app.stations[4].tracks[7]},
        {id=4, item=app.stations[4].tracks[11]},
        {id=4, item=app.stations[4].tracks[13]},
        {id=1, item=app.stations[1].breaks[7]},
    }},
    {title="The Longest Dozen", chapters={
        {id=5, item=app.stations[5].breaks[2]},
        {id=4, item=app.stations[4].tracks[14]},
        {id=3, item=app.stations[3].breaks[3]},
        {id=5, item=app.stations[5].breaks[4]},
        {id=5, item=app.stations[5].breaks[5]},
    }},
    {title="Front Row Seat", chapters={
        {id=4, item=app.stations[4].tracks[9]},
        {id=4, item=app.stations[4].tracks[10]},
        {id=4, item=app.stations[4].tracks[12]},
        {id=4, item=app.stations[4].tracks[15]},
    }},
    {title="Page Two", chapters={
        {id=2, item=app.stations[2].tracks[7]},
        {id=4, item=app.stations[4].tracks[21]},
    }},
    {title="The Little Sail", chapters={
        {id=7, item=app.stations[7].tracks[5]},
        {id=4, item=app.stations[4].tracks[22]},
    }},
    {title="Biscuit and the Tram", chapters={
        {id=3, item=app.stations[3].breaks[10]},
        {id=2, item=app.stations[2].breaks[9]},
        {id=4, item=app.stations[4].breaks[7]},
    }},
}
for _,story in ipairs(app.stories) do
    story.seconds=0
    for _,chapter in ipairs(story.chapters) do
        story.seconds=story.seconds+chapter.item.seconds
    end
end
