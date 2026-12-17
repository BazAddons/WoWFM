local _, app = ...
-- Each track has title, path (relative to WoW's root), seconds and optional artist.
app.stations = {
    {name="Booty Bay Beats", dial="101.3 FM", genre="Hip hop & R&B", tracks={}},
    {name="Blackrock Radio", dial="106.7 FM", genre="Rock & metal", tracks={}},
    {name="Stormwind Hits", dial="99.1 FM", genre="Pop & dance", tracks={}},
    {name="Trade Chat AM", dial="1337 AM", genre="Talk & comedy", tracks={}},
    {name="The Lion's Rest", dial="92.5 FM", genre="Folk & acoustic", tracks={}},
    {name="Spiritwalker Radio", dial="95.7 FM", genre="Soul & blues", tracks={}},
    {name="Netherwave", dial="107.9 FM", genre="Electronic", tracks={}},
    {name="Graveyard Shift", dial="103.1 FM", genre="Darkwave", tracks={}},
}
-- Both bands share the engraving from x=128 to x=384 on the full receiver.
app.bands={FM={low=88,step=4},AM={low=500,step=250}}
local order={}
for i,station in ipairs(app.stations) do
    station.breaks={}
    local value,band=station.dial:match("^([%d.]+) ([AF]M)$")
    station.band=band
    station.frequency=tonumber(value)
    local scale=app.bands[band]
    station.dialX=128+256*(station.frequency-scale.low)/(5*scale.step)
    order[i]=i
end
table.sort(order,function(a,b)
    local left,right=app.stations[a],app.stations[b]
    if left.band~=right.band then return left.band<right.band end
    return left.frequency<right.frequency
end)
for i,id in ipairs(order) do
    app.stations[id].higher=order[i%#order+1]
    app.stations[id].lower=order[(i-2)%#order+1]
end

-- Broadcast credits are shared by every mix and both receiver layouts.
app.artists={
    ["Eight of Each"]="Tek'jo",
    ["My Daddy Says We're Going Home"]="Tock Gearwhistle",
    ["I Only Wear Purples"]="Velvet Amethyst",
    ["Hold It Low"]="Caleb Ashgrove",
    ["Don't Tell the Warchief"]="The Back Table",
    ["Four on the Floor"]="Zala Fourwinds",
    ["Have You Tried the Bell?"]="Bram Bellows & the Watch",
    ["Did He Remember Me?"]="Lydia Westmere",
    ["Bet You Won't"]="Mae Holloway",
    ["Money on the Gnomes"]="Rusk Redridge",
    ["Winter Veil in Ironforge"]="Harlan Hearthstone",
    ["Who's Got Metzen?"]="Ruby Winters",
    ["I Was Just Thirsty"]="Six Copper",
    ["Ten Percent More Damage"]="Pippa Fairday",
    ["I Could Hear Your Heart"]="Vera Ashfall",
    ["He Made Room for Me"]="Silas Lowbank",
    ["They've Always Been There"]="Brog Stonebarrel",
    ["I Remember Bread"]="Alden Hearth",
    ["Out of Ammo"]="Jako & Kevin",
    ["Your Soul Is in My Bag"]="Vera Hexley",
    ["Ten Thousand Years"]="The Falathim Sisters",
    ["Shadowmeld"]="Lira Stillbough",
    ["I Thought She'd Be Smaller"]="The Backpedals",
    ["Blessing of Whatever"]="Brynna Brassbell",
    ["Windfury"]="Garrek Stormstep",
    ["The Longest Winter"]="The Frostwolf Regulars",
    ["You No Take Candle"]="Ned Wicklow",
    ["There He Go!"]="Pip Shortpurse",
    ["I'm a Ten in Razor Hill"]="Rokka Goldtusk",
    ["I Took the Wrong Zeppelin"]="Zani Tidefoot",
    ["Some Assembly Required"]="The Loose Stitches",
    ["Lok’tar, Mom!"]="Rok Redbraid",
    ["Don't Call Me Beef"]="Bram Softstep",
    ["Everybody Knows in Bloodhoof"]="Luma Longgrass",
    ["Grandmother's Hands"]="Tovan Reedhide",
    ["Pay Before You Eat"]="Marnie Quickplate",
    ["I Just Mopped That"]="Rikka Redrag",
    ["I Buried You on Tuesday"]="Oswin Plot",
    ["Walk Plebe"]="Talo Quickhide",
    ["You Pull It, You Tank It"]="The Side Doors",
    ["One Button Rotation"]="Felix Fizzwick",
    ["I'm Not a Mage!"]="Brother Alden Soot",
    ["Unkillable"]="Sir Aldric",
    ["Nothing Came Through"]="Ellis Ward",
    ["Mind the Step"]="Dorrin Brassbuckle",
    ["Last One in the Line"]="Bren Barleybeard",
    ["I Already Spent It"]="Skip Copperwell & Della Day",
    ["Murgle Gurgle"]="Professor Bixby Blunderfin & the Crystal Lake Chorus",
    ["The Note Beneath It All"]="Lethiel Dawnreed",
    ["Young Trust"]="The Deadwind Players",
    ["Too Hungry to Remember"]="The Milk Pail Five",
    ["Two Quick Taps"]="Nell Westbrook",
    ["For the Alliance"]="The Bellfounders",
    ["For the Horde"]="The Red Earth Choir",
    ["Our Tank Is a Gnome?"]="The Unsupervised",
    ["The Sight of Land"]="Cal Rook",
    ["The Day I Became a Man"]="Gimble & the Kickstands",
    ["Why's Westfall Paying?"]="The Unpaid Masons",
    ["Gold on the Dock"]="The Wharf Rats",
    ["Moar Dots"]="Minus Fifty",
    ["Stranglethorn"]="Page Twenty-Seven",
    ["What Happens Upstairs"]="The Second Floor",
    ["I Know That Hand"]="Ada Inkwell",
    ["Prismatic"]="Punch Card Choir",
    ["She Was Here Somewhere"]="The Long Walk",
    ["Exalted With Your Ex"]="Lina Redthread",
    ["I Was Guarding the Door"]="The Wetlands Regulars",
    ["Keep to the Road"]="The Wetlands Regulars",
    ["The Legend of Leroy"]="The Bent Shields",["I Only Brought the Thread"]="The Seam Allowance",
    ["She Can Heal You Now"]="Ivy Bell",["Going Twice"]="The Forge Band",
    ["My Mom's the Tank"]="The Unsupervised",["Who Built Your Bed"]="The Split Ends",
    ["Put It Back in My Hand"]="Halla Deepwell",["Empty Room"]="The Canal Boys",
    ["Water, Please"]="Cora Glass",["Don't Touch the Sheep"]="Cora Glass",
    ["I Was a River"]="Soli Reedrunner",["Summon Me"]="Pip Shortcast",
    ["Rogues Do It from Behind"]="Kit Quick & Nell Vane",["Number Six"]="Tilly Brasswhistle",
    ["Stop Trying to Tame My Wife"]="Bram Softstep",["She Can Have You, I Want My Bags Back"]="June Needham",
    ["I Sold That Wheel Three Times"]="Luta Dusttrail",["Paint Him Like That"]="Maren Vale",
    ["I Walk, She Rides"]="Tobin Hemm",["Nobody Move"]="Pip Fusewire & the House Guests",
    ["Where Does It Say"]="The Back Stairs",["She Got Hers Back"]="Dena Longstitch",
    ["Half for You"]="Kit Nettles & the Anchor Hands",["You Look Good in Blue"]="Sela Swiftbough",
    ["Run It Back"]="Little Brother",["Five Good Minutes"]="Tovan Dustmane",
    ["After You"]="Vera Vellum",["The Way He Wrote My Name"]="Brinna Slate",
    ["One and Only"]="The Fine Print",["I Come Up for You"]="Sela Reedwake",
    ["Leave the Four for Me"]="Orren Fell",["Spill a Little"]="Nessa Clayhoof",
    ["The Lady in White"]="The Milk Pail Five",["Right Town, Wrong Altitude"]="Nim Halfturn",
    ["Both Hands Free"]="Edric Latch",["Who's Leading Who"]="Mira Reedhoof",
    ["This Ain't a Parody"]="Tilly Two Spoons",
    ["Everybody's Still Here"]="Hollis Brightwater",["Everybody Look Over There"]="Sable Quickfingers",
    ["Disenchanted"]="Wren Dustshard",["See You in a Minute"]="Lucan Vale",
    ["My Hearthstone Still Thinks We're Together"]="The Inn Crowd",["BOOMKIN"]="Lil Moonfire",
    ["Sure, Ned"]="The Kazoo Brigade",["They Never Opened Mine"]="The Goldshire Pickers",
    ["I'm Not Coming Home"]="Elara Brightsong",
}
