local _,app=...
local loader=CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent",function()
    app.collectStations()
    if #app.stations==0 then
        SLASH_WOWFM1="/wowfm"
        SlashCmdList.WOWFM=function() print("WoW FM • Install or enable a station addon, then reload.") end
        SlashCmdList.WOWFM()
        return
    end
    app.buildReels()
    app.startRadio()
    app.startPanel()
    app.loginButton:GetScript("OnEvent")()
end)
