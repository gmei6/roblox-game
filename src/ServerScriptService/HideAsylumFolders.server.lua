-- Path: src/ServerScriptService/HideAsylumFolders.server.lua
-- ClassName: Script
-- RunContext: Legacy

-- Temporarily hides the asylum scaffold/decoration content (Asylum_Roof,
-- Asylum_Lights, Asylum_Props, ...) by reparenting it out of Workspace into
-- ReplicatedStorage instead of deleting it, so it stops rendering but can be
-- restored later by moving it back into Workspace.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

for _, child in Workspace:GetChildren() do
    if child.Name:match("^Asylum") then
        child.Parent = ReplicatedStorage
    end
end
