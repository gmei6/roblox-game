-- Path: src/ServerScriptService/ServerInit.server.lua
-- ClassName: Script
-- RunContext: Legacy

local ServerScriptService = game:GetService("ServerScriptService")
local SeatManager = require(ServerScriptService:WaitForChild("SeatManager"))

SeatManager.Init()
