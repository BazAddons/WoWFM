-- Cross-station references in original preset order.
local _, app = ...
local reels = {
    {title="The Lakeshire Letters", chapters={
        {4,"tracks",5},
        {4,"breaks",5},
        {4,"tracks",8},
        {4,"breaks",3},
        {5,"breaks",2},
        {4,"tracks",14},
    }},
    {title="The Missing Chair", chapters={
        {1,"breaks",4},
        {4,"breaks",2},
        {4,"tracks",9},
        {4,"tracks",10},
        {1,"breaks",6},
        {4,"tracks",12},
    }},
    {title="The Ratchet Caller", chapters={
        {4,"tracks",3},
        {4,"tracks",6},
        {1,"breaks",2},
        {4,"tracks",10},
    }},
    {title="The Fifth Seat", chapters={
        {4,"tracks",2},
        {4,"tracks",4},
        {4,"tracks",7},
        {4,"tracks",11},
        {4,"tracks",17},
    }},
    {title="The Drum at the Lift", chapters={
        {6,"breaks",1},
        {6,"breaks",2},
        {6,"breaks",3},
        {6,"breaks",4},
    }},
    {title="Night Rounds", chapters={
        {8,"breaks",1},
        {8,"breaks",2},
        {8,"breaks",3},
        {8,"breaks",4},
    }},
    {title="The Netherwave Relay", chapters={
        {7,"breaks",1},
        {7,"breaks",2},
        {7,"breaks",3},
        {4,"tracks",16},
    }},
    {title="The Forge Band", chapters={
        {2,"breaks",1},
        {2,"breaks",2},
        {2,"breaks",3},
        {2,"breaks",4},
    }},
    {title="The Red Linen Shirt", chapters={
        {3,"breaks",1},
        {3,"tracks",1},
        {3,"breaks",2},
    }},
    {title="Six Fishing Poles", chapters={
        {2,"tracks",1},
        {2,"breaks",2},
        {2,"breaks",3},
    }},
    {title="The Night Shift", chapters={
        {4,"tracks",7},
        {4,"tracks",11},
        {4,"tracks",13},
        {1,"breaks",7},
    }},
    {title="The Longest Dozen", chapters={
        {5,"breaks",2},
        {4,"tracks",14},
        {3,"breaks",3},
        {5,"breaks",4},
        {5,"breaks",5},
    }},
    {title="Front Row Seat", chapters={
        {4,"tracks",9},
        {4,"tracks",10},
        {4,"tracks",12},
        {4,"tracks",15},
    }},
    {title="Page Two", chapters={
        {2,"tracks",7},
        {4,"tracks",21},
    }},
    {title="The Little Sail", chapters={
        {7,"tracks",5},
        {4,"tracks",22},
    }},
    {title="Biscuit and the Tram", chapters={
        {3,"breaks",10},
        {2,"breaks",9},
        {4,"breaks",7},
    }},
}
function app.buildReels()
    app.stories={}
    for _,r in ipairs(reels) do
        local story={title=r.title,seconds=0,chapters={}}
        for _,ref in ipairs(r.chapters) do
            local id=app.legacy[ref[1]]
            local item=id and app.stations[id][ref[2]][ref[3]]
            if not item then break end
            table.insert(story.chapters,{id=id,item=item})
            story.seconds=story.seconds+item.seconds
        end
        if #story.chapters==#r.chapters then table.insert(app.stories,story) end
    end
end
