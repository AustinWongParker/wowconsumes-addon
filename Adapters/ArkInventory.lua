-- WoW Consumes adapter: ArkInventory. ArkInventory.API.ItemFrameLoadedIterate() lists its item buttons; each has
-- ARK_Data with blizzard_id (the bag), slot_id and loc_id. Only the live bags (not the bank, not offline
-- characters) are used. The bag window is ARKINV_Frame1.

local _, ns = ...

ns.AddAdapter({
    name = "ArkInventory",
    addons = { "ArkInventory" },
    order = 10,
    collect = function(add)
        local ark = _G.ArkInventory
        local api = ark and ark.API
        if not (api and api.ItemFrameLoadedIterate) then
            return
        end
        local bagLoc = ark.Const and ark.Const.Location and ark.Const.Location.Bag or 1
        for _, frame in api.ItemFrameLoadedIterate() do
            local data = type(frame) == "table" and frame.ARK_Data
            if data and data.loc_id == bagLoc
                    and not (api.LocationIsOffline and api.LocationIsOffline(data.loc_id)) then
                add(frame, data.blizzard_id, data.slot_id)
            end
        end
    end,
    anchor = function()
        return ns.Visible(_G.ARKINV_Frame1)
    end,
})
