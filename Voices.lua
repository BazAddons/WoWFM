-- SPDX-License-Identifier: MIT
-- The voice behind every WoW FM host and guest.
-- Spoken parts are recorded in ElevenLabs. Library voices belong to their
-- creators on the ElevenLabs voice library; custom voices were designed for
-- WoW FM. Add a row here whenever a new host, guest or caller is cast.
local _,app=...
app.voices={
    {name="Gravelbeard",         station="Blackrock Radio",    role="Host",  voice="Fjalar - Gruff Scottish Dwarf Warrior",            id="TLS15X9bCEDl1vGoUK57", source="ElevenLabs voice library"},
    {name="Copper Jack",         station="Booty Bay Beats",    role="Host",  voice="WoW FM - Booty Bay Beats - Copper Jack",           id="wFEJgZub9ihEbmOCN1tx", source="Custom, designed for WoW FM"},
    {name="Penny Shortchange",   station="Booty Bay Beats",    role="Host",  voice="Custom WoW FM voice",                                id="aOgV1BlCKxKZhsW4tOT7", source="Custom, designed for WoW FM"},
    {name="Short John Mithril", station="Booty Bay Beats",    role="Caller", voice="Short John Mithril",                      id="99LM23l6YBFGWV5k5CfK", source="Custom, designed for WoW FM"},
    {name="Old Tam",            station="Booty Bay Beats",    role="Caller", voice="Old Tam",                                 id="CBVkSF3j16OXsgeJilXv", source="Custom, designed for WoW FM"},
    {name="Madam Gizzlebolt",   station="Booty Bay Beats",    role="Caller", voice="Madam Gizzlebolt",                        id="1ylU8eWnYhbaw9A79YHB", source="Custom, designed for WoW FM"},
    {name="Kezzik",             station="Booty Bay Beats",    role="Caller", voice="Kezzik",                                  id="zLmHsJqxb5um1sBJNUTX", source="Custom, designed for WoW FM"},
    {name="Zubwa",              station="Booty Bay Beats",    role="Caller", voice="Zubwa",                                   id="PBe3yJBK1O8wCrIH7cGy", source="Custom, designed for WoW FM"},
    {name="Lacey Lightfoot",     station="Stormwind Hits",     role="Host",  voice="Veda Sky - Sweet, Real & Interactive",             id="ufIE5LzEQaxC6o6nZyLw", source="ElevenLabs voice library"},
    {name="Rory Vance", station="Stormwind Hits", role="Co-host", voice="Rory Vance", id="uuJhQx8t72enH2agjTlD", source="Custom, designed for WoW FM"},
    {name="Guard Haldon", station="Stormwind Hits", role="Caller", voice="Guard Haldon", id="6E4BSYlBXXURyor2kZeQ", source="Custom, designed for WoW FM"},
    {name="Aunt Cordelia", station="Stormwind Hits", role="Caller", voice="Elsie Marlow (misnamed in the library; this is Aunt Cordelia)", id="cTHKGSx3KW3Cwgh9a2DO", source="Custom, designed for WoW FM"},
    {name="Fizzy Coggleton", station="Stormwind Hits", role="Caller", voice="Aunt Cordelia (misnamed in the library; this is Fizzy Coggleton)", id="Ysx63WCHQPjLY5LOzCmk", source="Custom, designed for WoW FM"},
    {name="Elsie Marlow", station="Stormwind Hits", role="Caller", voice="WoW FM - Stormwind Hits - Elsie Marlow", id="Sg5k1jKBGPqLgcbMAJob", source="Custom, designed for WoW FM"},
    {name="Hester Thimble", station="Stormwind Hits", role="Caller", voice="WoW FM - Stormwind Hits - Hester Thimble", id="CwGeEOuuBwNeKLneA9Gg", source="Custom, designed for WoW FM"},
    {name="Pell", station="Stormwind Hits", role="Caller", voice="WoW FM - Stormwind Hits - Pell", id="W6meJj4cV37uG2qt2S3o", source="Custom, designed for WoW FM"},
    {name="Grizzle Copperpinch", station="Trade Chat AM",      role="Host",  voice="WoW FM - Trade Chat AM - Grizzle Copperpinch",     id="QorDF5KPFrpTN7rsPBz4", source="Custom, designed for WoW FM"},
    {name="Finn Oakheart",       station="The Lion's Rest",    role="Host",  voice="Jemmy | Gentle Irish Storyteller",                 id="Yg7BKOYPrU9JNQAHZV3V", source="ElevenLabs voice library"},
    {name="Deepwater",           station="Spiritwalker Radio", role="Host",  voice="Leo Ashcraft - Late-Night Radio Host",             id="oJUpLOe3yEYTEIjO6ddh", source="ElevenLabs voice library"},
    {name="Unit 107.9",          station="Netherwave",         role="Host",  voice="Alan Ace - Quirky & Energetic Scientist Character", id="1riC9LCgsmhq4ZULTvAz", source="ElevenLabs voice library"},
    {name="Pip Sparkwhistle",    station="Blackrock Radio",    role="Co-host", voice="Zibby - Quirky, Nerdy & Dorky Sidekick",        id="wIzYfKZE8c87XZD7bDLH", source="ElevenLabs voice library"},
    {name="Old Mother Gravelbeard", station="Blackrock Radio", role="Caller", voice="Old Mother Gravelbeard",                         id="n7w22TWiZBM6qP6rccSZ", source="Custom, designed for WoW FM"},
    {name="Durgan Ironfold",     station="Blackrock Radio",    role="Caller", voice="Durgan Ironfold",                                 id="czQJPWgCHbcS1UMiLnoF", source="Custom, designed for WoW FM"},
    {name="Fizzwick Gearlock",   station="Blackrock Radio",    role="Caller", voice="Fizzwick Gearlock",                               id="8dVd0sSyMlolnl0Uogoh", source="Custom, designed for WoW FM"},
    {name="Marla Haybrook",      station="Blackrock Radio",    role="Caller", voice="Marla Haybrook",                                  id="MmY3d7ZI6JaSqNbWkbbu", source="Custom, designed for WoW FM"},
    {name="Brother Aldous",      station="Blackrock Radio",    role="Caller", voice="Brother Aldous",                                  id="unh9V3tRFFBN57GkaTzf", source="Custom, designed for WoW FM"},
    {name="Snorri the Kid",      station="Blackrock Radio",    role="Caller", voice="Snorri",                                          id="Oz5ynKN1zeAvYeeeo7Jd", source="Custom, designed for WoW FM"},
    {name="Mortimer Graves",     station="Graveyard Shift",    role="Host",  voice="Axel Vale Gothic - Narration",                     id="O5bBtZsMTbGEcxBOfgH4", source="ElevenLabs voice library"},
}
-- Guests visiting another station use their own row above.
-- Blackrock Radio guests: Copper Jack, Penny Shortchange, Grizzle Copperpinch, Lacey Lightfoot.
