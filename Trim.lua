local _, app = ...
-- The Forever Spellbook sheets have a plain lower corner and two straight edges.
-- Mirror those regions so no title bar or portrait appears on the receiver.
local sheets = {
    corner = {8069116, 17/1024, 57/1024, 157/512, 197/512},
    side   = {8069114, 17/512, 57/512, 0, 1},
    rail   = {8069118, 0, 1, 157/512, 197/512},
}

function app.copper(frame, compact)
    local _,_,_,version = GetBuildInfo()
    if version < 16000 or version >= 17000 then return false end
    local pad = compact and 8 or 0
    -- Keep corners square when the guide switches between its two heights.
    local inset=24-pad
    local left,right={-pad,inset,-inset},{inset,-inset,pad}
    local top,bottom={pad,-inset,inset},{-inset,inset,-pad}
    local parts = {}
    for row=1,3 do
        for col=1,3 do
            if row~=2 or col~=2 then
                local sheet = row==2 and sheets.side or col==2 and sheets.rail or sheets.corner
                local id,u,v,t,b = unpack(sheet)
                if col==3 then u,v=v,u end
                if row==1 then t,b=b,t end
                local part=frame:CreateTexture(nil,"BORDER")
                parts[#parts+1]=part
                if not part:SetTexture(id) then
                    for _,piece in ipairs(parts) do piece:Hide() end
                    return false
                end
                part:SetTexCoord(u,v,t,b)
                local start=(row==3 and "BOTTOM" or "TOP")..(col==3 and "RIGHT" or "LEFT")
                local finish=(row==1 and "TOP" or "BOTTOM")..(col==1 and "LEFT" or "RIGHT")
                part:SetPoint("TOPLEFT",frame,start,left[col],top[row])
                part:SetPoint("BOTTOMRIGHT",frame,finish,right[col],bottom[row])
            end
        end
    end
    return parts
end
