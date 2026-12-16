# Renders the TV at picture size L in AddonStudio (headless, the addon's own code and textures) for make-images.ps1.
param([string]$Shot = 'F:\Root\GIT\Agents\WoW\tools\addonstudio\shot.ps1')
$sh = $Shot; $a = (Resolve-Path (Join-Path $PSScriptRoot '..\..\addon\ForeverTV')).Path; $o = "$PSScriptRoot\"
$s="SlashCmdList.FOREVERTV('tv');;SlashCmdList.FOREVERTV('');;if ChatFrame1 then ChatFrame1:Hide() end"
$l="ForeverTVFrame:SetSize(972,600)"
& $sh -Addon $a -Out ($o+'render-casing.png') -Slash "" -HideGameUi -Run "$s;;$l"
& $sh -Addon $a -Out ($o+'render-drawer.png') -Slash "" -HideGameUi -Run "$s;;$l;;for _,c in ipairs({ForeverTVSkin:GetChildren()}) do if c:IsObjectType('Button') and not c:GetName() and c:GetScript('OnClick') then c:GetScript('OnClick')(c) end end"
& $sh -Addon $a -Out ($o+'render-plain.png') -Slash "" -HideGameUi -Run "SlashCmdList.FOREVERTV('');;if ChatFrame1 then ChatFrame1:Hide() end;;$l;;ForeverTVGear:GetScript('OnClick')(ForeverTVGear)"
