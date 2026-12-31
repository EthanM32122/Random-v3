$base = "https://blacket.srn73.com/"
$files = @(
"index.html","index.CTWtH-y8.js","index.CD2Zd6Qo.css","static/logo.png","static/background.svg","static/fonts/Puffet.ttf",
"Home.CXbW9hi8.js","index.D2kJRvMU.js","leaderboard.module.D1cYscBW.js","leaderboard.UZK7ILdG.css","index.CeMAxbQQ.js","index.9u5D27uM.css","Home.CgLBE6p9.css","Authentication.BdTsgpaZ.js","index.mtTpV_JW.js","index.w6QmrmR1.css","Authentication.xKADIDS4.css","Legal.rsLdan9w.js","Legal.CzG07LAN.css","Rules.CU-hhyz5.js","formatTime.DH0GHtUv.js","index.CLiS2MLX.js","Rules.lu1Az_w-.css","Dashboard.26__44Fi.js","index.7dOXDfK2.js","index.C7Ux1ZBo.css","index.Dq2m8erx.js","index.C7AGh7F9.js","toConsumableArray.D1tDT4cW.js","blookChance.Ba3JmEFK.js","index.CeNdKRhN.css","index.CY6ZyjH1.js","index.CBfSwq3k.css","index.DMMFHwVo.js","index.m0jy-tEg.css","NotFound.DbEpTmRc.js","index.oozENxaL.js","Dashboard.p7mHUtIF.css","Leaderboard.QZWNj1lG.js","index.CrSf3Z5E.js","index.Swn4CSoN.css","Chat.C6bXWGfx.js","index.BVwTZ4-j.js","Chat.BabokQNT.css","TradingPlaza.CD3MdMAu.js","Brender.BQKOLdet.js","tiles.K5bz8qx4.js","TradingPlaza.BTHTiC5f.css","Market.MFD-yGQH.js","index.CDMleWo2.js","index.luaJsbVi.css","market.module.BV8NGACs.js","index.C_8fJHYk.js","Pack3D.CKKikyqx.js","Pack3D.QD-0eVS0.css","index.8KpArHvJ.js","market.7D7d81Fo.css","Forbidden.w4q8SLco.js","Inventory.Dc9cC3kP.js","index.BvSvCc06.js","index.ClesqZUZ.css","index.stlebbfp.js","index.XjpjBN6V.css","Inventory.DQAN_Zzo.css","AuctionHouse.CazpWTYc.js","AuctionHouse.Bp-VBzdn.css","Settings.B_SAm5PI.js","index.ByyD-t1V.js","index.BkfZeDv0.css","index.CEAYLRTG.js","index.DjCecQbr.css","Settings.DnM--l7E.css","Billing.DfvxY9MO.js","Billing.CilMAble.css","News.B7aIsouV.js","News.JLH2R6MO.css","Credits.lr5TAaTX.js","Credits.BA0m32oI.css","Store.C1g2GptT.js","Store.BD3ZbgMj.css","MapEditor.al-XbX3p.js","MapEditor.x6tTena4.css","Staff.3yz_KNs5.js","Staff.ocmbED2v.css","Packs.D7D5eMfE.js","LinkDiscord.C5uR00I3.js"
)
$ok=0; $fail=@()
foreach($f in $files){
  $url = $base + $f
  $out = Join-Path "blacket_source" $f
  $dir = Split-Path $out -Parent
  if(!(Test-Path $dir)){ New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  try {
    Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing
    $ok++
  } catch {
    $fail += $f
  }
}
"ok=$ok fail=$($fail.Count)"
if($fail.Count -gt 0){ $fail -join "," }
