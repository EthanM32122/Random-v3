$ErrorActionPreference = "Stop"
$prefix = "http://localhost:8080/"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$dbPath = Join-Path $root "data\db.json"

function Load-Db {
  if (!(Test-Path $dbPath)) { return @{ users=@{}; sessions=@{}; bans=@{}; mutes=@{}; trades=@(); chat=@(); nextTradeId=1; news=@(); credits=@() } }
  $raw = Get-Content $dbPath -Raw -Encoding UTF8
  if ([string]::IsNullOrWhiteSpace($raw)) { return @{ users=@{}; sessions=@{}; bans=@{}; mutes=@{}; trades=@(); chat=@(); nextTradeId=1; news=@(); credits=@() } }
  $obj = $raw | ConvertFrom-Json
  function To-Hashtable($o) {
    if ($null -eq $o) { return $null }
    if ($o -is [System.Collections.IDictionary]) { return $o }
    if ($o -is [psobject]) { $h=@{}; foreach($p in $o.PSObject.Properties){ $h[$p.Name]=To-HashtableValue $p.Value }; return $h }
    return $o
  }
  function To-HashtableValue($v) {
    if ($null -eq $v) { return $null }
    if ($v -is [string] -or $v -is [bool] -or $v -is [int] -or $v -is [long] -or $v -is [double] -or $v -is [decimal]) { return $v }
    if ($v -is [System.Collections.IDictionary]) { $h=@{}; foreach($k in $v.Keys){ $h[$k]=To-HashtableValue $v[$k] }; return $h }
    if ($v -is [psobject]) { $h=@{}; foreach($p in $v.PSObject.Properties){ $h[$p.Name]=To-HashtableValue $p.Value }; return $h }
    if ($v -is [System.Collections.IEnumerable] -and -not ($v -is [string])) { $arr=@(); foreach($x in $v){ $arr += ,(To-HashtableValue $x) }; return $arr }
    return $v
  }
  $db = To-Hashtable $obj
  if (-not $db.users) { $db.users = @{} }
  if (-not $db.sessions) { $db.sessions = @{} }
  if (-not $db.bans) { $db.bans = @{} }
  if (-not $db.mutes) { $db.mutes = @{} }
  if (-not $db.trades) { $db.trades = @() }
  if (-not $db.chat) { $db.chat = @() }
  if (-not $db.nextTradeId) { $db.nextTradeId = 1 }
  if (-not $db.news) { $db.news = @() }
  if (-not $db.credits) { $db.credits = @() }
  return $db
}
function Save-Db($db) {
  $dir = Split-Path $dbPath -Parent
  if (!(Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  $json = $db | ConvertTo-Json -Depth 30 -Compress
  [System.IO.File]::WriteAllText($dbPath, $json, [System.Text.Encoding]::UTF8)
}
function New-Token() { $bytes = New-Object byte[] 32; [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes); return ([System.BitConverter]::ToString($bytes)).Replace('-','').ToLower() }
function Hash-Password($password, $salt) { $sha=[System.Security.Cryptography.SHA256]::Create(); $bytes=[System.Text.Encoding]::UTF8.GetBytes("$salt|$password"); $hash=$sha.ComputeHash($bytes); return ([System.BitConverter]::ToString($hash)).Replace('-','').ToLower() }
function Normalize-Name($name) { if ($null -eq $name) { return "" }; return ([string]$name).Trim() }
function Name-Key($name) { return (Normalize-Name $name).ToLower() }
function Is-AdminUser($user) { return $user -and $user.username -and ((Name-Key $user.username) -eq 'ethan32') }
function Is-Safe-Name($name) { return ($name -match '^[A-Za-z0-9_\-\.]{1,32}$') }

function Ensure-UserShape($user) {
  if (-not $user.ContainsKey('id')) { $user.id = [int](Get-Random -Minimum 1000 -Maximum 999999) }
  if (-not $user.ContainsKey('username')) { $user.username = 'Player' }
  if (-not $user.ContainsKey('email')) { $user.email = ($user.username.ToLower() + '@local.blooket') }
  if (-not $user.ContainsKey('role')) { $user.role = 'Member' }
  if (-not $user.ContainsKey('tokens')) { $user.tokens = 500 }
  if (-not $user.ContainsKey('diamonds')) { $user.diamonds = 100 }
  if (-not $user.ContainsKey('crystals')) { $user.crystals = 0 }
  if (-not $user.ContainsKey('exp')) { $user.exp = 0 }
  if (-not $user.ContainsKey('blooks')) { $user.blooks = @{} }
  if (-not $user.ContainsKey('items')) { $user.items = @() }
  if (-not $user.ContainsKey('badges')) { $user.badges = @() }
  if (-not $user.ContainsKey('banners')) { $user.banners = @() }
  if (-not $user.ContainsKey('emotes')) { $user.emotes = @() }
  if (-not $user.ContainsKey('titles')) { $user.titles = @() }
  if (-not $user.ContainsKey('fonts')) { $user.fonts = @() }
  if (-not $user.ContainsKey('friends')) { $user.friends = @() }
  if (-not $user.ContainsKey('clans')) { $user.clans = @() }
  if (-not $user.ContainsKey('settings')) { $user.settings = @{} }
  if (-not $user.ContainsKey('misc')) { $user.misc = @{} }
  if (-not $user.ContainsKey('otpEnabled')) { $user.otpEnabled = $false }
  if (-not $user.ContainsKey('verified')) { $user.verified = $true }
  if (-not $user.ContainsKey('readRules')) { $user.readRules = $true }
  foreach ($k in @('avatar','banner','color1','color2','font','title','mutedUntil')) { if (-not $user.ContainsKey($k)) { $user[$k] = $null } }
  if (-not $user.ContainsKey('createdAt')) { $user.createdAt = (Get-Date).ToString('o') }
  if (-not $user.ContainsKey('passwordHash')) { $user.passwordHash = '' }
  if (-not $user.ContainsKey('salt')) { $user.salt = '' }
  if (-not $user.ContainsKey('isAdmin')) { $user.isAdmin = $false }
  if (-not $user.ContainsKey('banned')) { $user.banned = $false }
  if (-not $user.ContainsKey('banReason')) { $user.banReason = '' }
  if (-not $user.ContainsKey('muteReason')) { $user.muteReason = '' }
  if (Is-AdminUser $user) { $user.isAdmin = $true; $user.role = 'Admin' }
  return $user
}
function Public-User($user) {
  if ($null -eq $user) { return $null }
  $u = @{}
  foreach ($k in @('id','username','email','role','tokens','diamonds','crystals','exp','blooks','items','badges','banners','emotes','titles','fonts','friends','clans','settings','misc','otpEnabled','verified','readRules','avatar','banner','color1','color2','font','title','createdAt','isAdmin','banned','banReason','mutedUntil','muteReason')) { if ($user.ContainsKey($k)) { $u[$k] = $user[$k] } }
  return $u
}
function Get-AuthToken($req) { $auth = $req.Headers['Authorization']; if ([string]::IsNullOrWhiteSpace($auth)) { return $null }; return $auth.Trim() }
function Get-UserFromRequest($db, $req) {
  $token = Get-AuthToken $req; if (-not $token) { return $null }
  if (-not $db.sessions.ContainsKey($token)) { return $null }
  $usernameKey = $db.sessions[$token]; if (-not $db.users.ContainsKey($usernameKey)) { return $null }
  return (Ensure-UserShape $db.users[$usernameKey])
}
function Send-Json($ctx, $obj, $code=200) {
  $json = $obj | ConvertTo-Json -Depth 30 -Compress
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
  $ctx.Response.StatusCode = $code
  $ctx.Response.ContentType = 'application/json; charset=utf-8'
  $ctx.Response.AddHeader('Access-Control-Allow-Origin','*')
  $ctx.Response.AddHeader('Access-Control-Allow-Headers','Content-Type, Authorization, X-Requested-With')
  $ctx.Response.AddHeader('Access-Control-Allow-Methods','GET,POST,PATCH,PUT,DELETE,OPTIONS')
  $ctx.Response.AddHeader('Cache-Control','no-store')
  $ctx.Response.ContentLength64 = $bytes.Length
  $ctx.Response.OutputStream.Write($bytes,0,$bytes.Length)
  $ctx.Response.OutputStream.Close()
}
function Send-Bytes($ctx, $bytes, $contentType='application/octet-stream', $code=200, $cache='public, max-age=3600') {
  $ctx.Response.StatusCode = $code
  $ctx.Response.ContentType = $contentType
  $ctx.Response.AddHeader('Access-Control-Allow-Origin','*')
  $ctx.Response.AddHeader('Cache-Control',$cache)
  $ctx.Response.ContentLength64 = $bytes.Length
  $ctx.Response.OutputStream.Write($bytes,0,$bytes.Length)
  $ctx.Response.OutputStream.Close()
}
function Send-Text($ctx, $text, $code=200, $contentType='text/plain; charset=utf-8') { $bytes=[System.Text.Encoding]::UTF8.GetBytes($text); Send-Bytes $ctx $bytes $contentType $code 'no-store' }
function Get-ContentType($path) {
  switch ([IO.Path]::GetExtension($path).ToLower()) {
    '.html' { 'text/html; charset=utf-8' } '.js' { 'application/javascript; charset=utf-8' } '.css' { 'text/css; charset=utf-8' }
    '.svg' { 'image/svg+xml' } '.png' { 'image/png' } '.jpg' { 'image/jpeg' } '.jpeg' { 'image/jpeg' } '.gif' { 'image/gif' }
    '.woff' { 'font/woff' } '.woff2' { 'font/woff2' } '.ttf' { 'font/ttf' } '.json' { 'application/json; charset=utf-8' }
    '.ogg' { 'audio/ogg' } '.mp3' { 'audio/mpeg' } '.webp' { 'image/webp' } default { 'application/octet-stream' }
  }
}
function Read-BodyJson($req) {
  try {
    if (-not $req.HasEntityBody) { return $null }
    $reader = New-Object IO.StreamReader($req.InputStream, $req.ContentEncoding)
    $body = $reader.ReadToEnd(); $reader.Close()
    if ([string]::IsNullOrWhiteSpace($body)) { return $null }
    return $body | ConvertFrom-Json
  } catch { return $null }
}
# simple per-IP rate limit
$rate = @{}
function Check-Rate($ip) {
  $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  if (-not $rate.ContainsKey($ip)) { $rate[$ip] = @{ windowStart=$now; count=0 } }
  $entry = $rate[$ip]; if (($now - $entry.windowStart) -ge 10) { $entry.windowStart=$now; $entry.count=0 }
  $entry.count = [int]$entry.count + 1; return ($entry.count -le 120)
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($prefix)
$listener.Start()
Write-Host "Blacket local server running at http://localhost:8080/"
Write-Host "Serving: $root"
Write-Host "Admin panel: http://localhost:8080/admin.html (only Ethan32 can use admin actions/API)"
Write-Host "Press Ctrl+C to stop."

try {
  while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    try {
      $req = $ctx.Request; $path = $req.Url.AbsolutePath; $method = $req.HttpMethod.ToUpper(); $ip = $req.RemoteEndPoint.Address.ToString()
      if (-not (Check-Rate $ip)) { Send-Json $ctx @{ error = 'Too many requests' } 429; continue }

      if ($method -eq 'OPTIONS') {
        $ctx.Response.StatusCode = 204
        $ctx.Response.AddHeader('Access-Control-Allow-Origin','*')
        $ctx.Response.AddHeader('Access-Control-Allow-Methods','GET,POST,PATCH,PUT,DELETE,OPTIONS')
        $ctx.Response.AddHeader('Access-Control-Allow-Headers','Content-Type, Authorization, X-Requested-With')
        $ctx.Response.ContentLength64 = 0
        $ctx.Response.OutputStream.Close()
        continue
      }

      # socket.io stub (minimal polling)
      if ($path.StartsWith('/socket.io')) {
        $transport = $req.QueryString['transport']; $sid = $req.QueryString['sid']
        if ($method -eq 'GET' -and $transport -eq 'polling' -and [string]::IsNullOrEmpty($sid)) {
          $payload = '0{"sid":"mock_sid","upgrades":[],"pingInterval":25000,"pingTimeout":20000,"maxPayload":1000000}40{"sid":"mock_sid2"}'
          Send-Bytes $ctx ([System.Text.Encoding]::UTF8.GetBytes($payload)) 'text/plain; charset=UTF-8' 200 'no-store'; continue
        }
        if ($method -eq 'POST' -and $transport -eq 'polling') {
          try { if ($req.HasEntityBody) { $reader = New-Object IO.StreamReader($req.InputStream); $null = $reader.ReadToEnd(); $reader.Close() } } catch {}
          Send-Bytes $ctx ([System.Text.Encoding]::UTF8.GetBytes('ok')) 'text/plain; charset=UTF-8' 200 'no-store'; continue
        }
        Send-Bytes $ctx ([System.Text.Encoding]::UTF8.GetBytes('6')) 'text/plain; charset=UTF-8' 200 'no-store'; continue
      }

      $db = Load-Db

      # AUTH
      if ($path -eq '/api/auth/register' -and $method -eq 'POST') {
        $body = Read-BodyJson $req; $username = Normalize-Name $body.username; $password = [string]$body.password
        if (-not (Is-Safe-Name $username)) { Send-Json $ctx @{ error='Invalid username. Use 1-32 chars: letters, numbers, _ - .' } 400; continue }
        if ([string]::IsNullOrWhiteSpace($password) -or $password.Length -lt 4) { Send-Json $ctx @{ error='Password must be at least 4 characters.' } 400; continue }
        $key = Name-Key $username; if ($db.users.ContainsKey($key)) { Send-Json $ctx @{ error='Username already taken.' } 409; continue }
        $salt = New-Token
        $user = Ensure-UserShape @{ id=[int](Get-Random -Minimum 1000 -Maximum 999999); username=$username; email=($username.ToLower()+'@local.blooket'); role='Member'; tokens=500; diamonds=100; crystals=10; exp=0; blooks=@{}; items=@(); badges=@(); banners=@(); emotes=@(); titles=@(); fonts=@(); friends=@(); clans=@(); settings=@{}; misc=@{}; otpEnabled=$false; verified=$true; readRules=$true; avatar=$null; banner=$null; color1=$null; color2=$null; font=$null; title=$null; createdAt=(Get-Date).ToString('o'); passwordHash=(Hash-Password $password $salt); salt=$salt; isAdmin=$false; banned=$false; banReason=''; mutedUntil=$null; muteReason='' }
        $db.users[$key] = $user; $token = New-Token; $db.sessions[$token] = $key; Save-Db $db
        Send-Json $ctx @{ token=$token; user=(Public-User $user) }; continue
      }
      if ($path -eq '/api/auth/login' -and $method -eq 'POST') {
        $body = Read-BodyJson $req; $username = Normalize-Name $body.username; $password = [string]$body.password; $key = Name-Key $username
        if (-not $db.users.ContainsKey($key)) { Send-Json $ctx @{ error='Invalid username or password.' } 401; continue }
        $user = Ensure-UserShape $db.users[$key]
        $ok = $false
        if ($user.salt -and $user.passwordHash) { $ok = ((Hash-Password $password $user.salt) -eq $user.passwordHash) }
        else { $user.salt = New-Token; $user.passwordHash = Hash-Password $password $user.salt; $ok = $true }
        if (-not $ok) { Send-Json $ctx @{ error='Invalid username or password.' } 401; continue }
        if ($user.banned) { Send-Json $ctx @{ error=('Banned: ' + $user.banReason) } 403; continue }
        $db.users[$key] = $user; $token = New-Token; $db.sessions[$token] = $key; Save-Db $db
        Send-Json $ctx @{ token=$token; user=(Public-User $user) }; continue
      }
      if ($path -eq '/api/auth/logout' -and $method -eq 'POST') {
        $token = Get-AuthToken $req; if ($token -and $db.sessions.ContainsKey($token)) { $db.sessions.Remove($token); Save-Db $db }
        Send-Json $ctx @{ success=$true }; continue
      }

      # USERS
      if ($path -eq '/api/users/me' -and $method -eq 'GET') {
        $user = Get-UserFromRequest $db $req
        if (-not $user) {
          # Local-dev fallback: return a guest so the SPA can boot without the original auth flow.
          # Real admin actions still require logging in as Ethan32.
          $guest = Ensure-UserShape @{ id=1; username='Guest'; role='Guest'; tokens=500; diamonds=100; crystals=10; exp=0; blooks=@{}; readRules=$true; verified=$true; isAdmin=$false }
          Send-Json $ctx (Public-User $guest); continue
        }
        if ($user.banned) { Send-Json $ctx @{ error=('Banned: ' + $user.banReason) } 403; continue }
        $db.users[(Name-Key $user.username)] = $user; Save-Db $db
        Send-Json $ctx (Public-User $user); continue
      }
      if ($path -eq '/api/users/transactions' -and $method -eq 'GET') { Send-Json $ctx @{ transactions=@(); count=0 }; continue }
      if ($path -like '/api/users/*' -and $method -eq 'GET') {
        $name = $path.Split('/')[-1]; $k = Name-Key $name
        if ($db.users.ContainsKey($k)) { Send-Json $ctx (Public-User (Ensure-UserShape $db.users[$k])) } else { Send-Json $ctx @{ error='User not found' } 404 }
        continue
      }

      # ADMIN (only Ethan32)
      if ($path.StartsWith('/api/admin/')) {
        $user = Get-UserFromRequest $db $req
        if (-not $user) { Send-Json $ctx @{ error='Unauthorized' } 401; continue }
        if (-not (Is-AdminUser $user)) { Send-Json $ctx @{ error='Forbidden: only Ethan32 can access admin actions.' } 403; continue }
        if ($path -eq '/api/admin/state' -and $method -eq 'GET') {
          $users=@(); foreach($k in $db.users.Keys){ $users += ,(Public-User (Ensure-UserShape $db.users[$k])) }
          Send-Json $ctx @{ ok=$true; admin=$user.username; users=$users; trades=$db.trades; bans=$db.bans; mutes=$db.mutes; news=$db.news; credits=$db.credits }; continue
        }
        $body = Read-BodyJson $req
        if ($path -eq '/api/admin/grant-tokens' -and $method -eq 'POST') {
          $k = Name-Key $body.username; $amt=[int]$body.amount; if (-not $db.users.ContainsKey($k)) { Send-Json $ctx @{error='User not found'} 404; continue }
          $tu=Ensure-UserShape $db.users[$k]; $tu.tokens=[int]$tu.tokens + $amt; $db.users[$k]=$tu; Save-Db $db; Send-Json $ctx @{success=$true; user=(Public-User $tu)}; continue
        }
        if ($path -eq '/api/admin/grant-diamonds' -and $method -eq 'POST') {
          $k = Name-Key $body.username; $amt=[int]$body.amount; if (-not $db.users.ContainsKey($k)) { Send-Json $ctx @{error='User not found'} 404; continue }
          $tu=Ensure-UserShape $db.users[$k]; $tu.diamonds=[int]$tu.diamonds + $amt; $db.users[$k]=$tu; Save-Db $db; Send-Json $ctx @{success=$true; user=(Public-User $tu)}; continue
        }
        if ($path -eq '/api/admin/grant-blook' -and $method -eq 'POST') {
          $k = Name-Key $body.username; $blook=Normalize-Name $body.blook; $qty=[int]$body.amount; if ($qty -le 0) { $qty=1 }
          if (-not $db.users.ContainsKey($k)) { Send-Json $ctx @{error='User not found'} 404; continue }
          if ([string]::IsNullOrWhiteSpace($blook)) { Send-Json $ctx @{error='Blook name required'} 400; continue }
          $tu=Ensure-UserShape $db.users[$k]; if (-not $tu.blooks) { $tu.blooks=@{} }
          $cur=0; if ($tu.blooks.ContainsKey($blook)) { $cur=[int]$tu.blooks[$blook] }; $tu.blooks[$blook]=$cur+$qty
          $db.users[$k]=$tu; Save-Db $db; Send-Json $ctx @{success=$true; user=(Public-User $tu)}; continue
        }
        if ($path -eq '/api/admin/remove-blook' -and $method -eq 'POST') {
          $k = Name-Key $body.username; $blook=Normalize-Name $body.blook; $qty=[int]$body.amount; if ($qty -le 0) { $qty=1 }
          if (-not $db.users.ContainsKey($k)) { Send-Json $ctx @{error='User not found'} 404; continue }
          $tu=Ensure-UserShape $db.users[$k]
          if ($tu.blooks -and $tu.blooks.ContainsKey($blook)) { $cur=[int]$tu.blooks[$blook]-$qty; if($cur -le 0){ $tu.blooks.Remove($blook) } else { $tu.blooks[$blook]=$cur } }
          $db.users[$k]=$tu; Save-Db $db; Send-Json $ctx @{success=$true; user=(Public-User $tu)}; continue
        }
        if ($path -eq '/api/admin/ban' -and $method -eq 'POST') {
          $k = Name-Key $body.username; $reason=[string]$body.reason; if (-not $db.users.ContainsKey($k)) { Send-Json $ctx @{error='User not found'} 404; continue }
          $tu=Ensure-UserShape $db.users[$k]; if (Is-AdminUser $tu) { Send-Json $ctx @{error='Cannot ban Ethan32.'} 400; continue }
          $tu.banned=$true; $tu.banReason = if($reason){$reason}else{'Banned by admin'}; $db.bans[$k]=@{username=$tu.username; reason=$tu.banReason; at=(Get-Date).ToString('o')}
          $db.users[$k]=$tu; Save-Db $db; Send-Json $ctx @{success=$true; user=(Public-User $tu)}; continue
        }
        if ($path -eq '/api/admin/unban' -and $method -eq 'POST') {
          $k = Name-Key $body.username; if (-not $db.users.ContainsKey($k)) { Send-Json $ctx @{error='User not found'} 404; continue }
          $tu=Ensure-UserShape $db.users[$k]; $tu.banned=$false; $tu.banReason=''; if($db.bans.ContainsKey($k)){ $db.bans.Remove($k) }
          $db.users[$k]=$tu; Save-Db $db; Send-Json $ctx @{success=$true; user=(Public-User $tu)}; continue
        }
        if ($path -eq '/api/admin/mute' -and $method -eq 'POST') {
          $k = Name-Key $body.username; $minutes=[int]$body.minutes; if($minutes -le 0){$minutes=10}; $reason=[string]$body.reason
          if (-not $db.users.ContainsKey($k)) { Send-Json $ctx @{error='User not found'} 404; continue }
          $tu=Ensure-UserShape $db.users[$k]; if (Is-AdminUser $tu) { Send-Json $ctx @{error='Cannot mute Ethan32.'} 400; continue }
          $until=(Get-Date).AddMinutes($minutes).ToString('o'); $tu.mutedUntil=$until; $tu.muteReason=if($reason){$reason}else{'Muted by admin'}
          $db.mutes[$k]=@{username=$tu.username; mutedUntil=$until; reason=$tu.muteReason}; $db.users[$k]=$tu; Save-Db $db; Send-Json $ctx @{success=$true; user=(Public-User $tu)}; continue
        }
        if ($path -eq '/api/admin/unmute' -and $method -eq 'POST') {
          $k = Name-Key $body.username; if (-not $db.users.ContainsKey($k)) { Send-Json $ctx @{error='User not found'} 404; continue }
          $tu=Ensure-UserShape $db.users[$k]; $tu.mutedUntil=$null; $tu.muteReason=''; if($db.mutes.ContainsKey($k)){ $db.mutes.Remove($k) }
          $db.users[$k]=$tu; Save-Db $db; Send-Json $ctx @{success=$true; user=(Public-User $tu)}; continue
        }
        if ($path -eq '/api/admin/delete-user' -and $method -eq 'POST') {
          $k = Name-Key $body.username; if (-not $db.users.ContainsKey($k)) { Send-Json $ctx @{error='User not found'} 404; continue }
          $tu=Ensure-UserShape $db.users[$k]; if (Is-AdminUser $tu) { Send-Json $ctx @{error='Cannot delete Ethan32.'} 400; continue }
          $db.users.Remove($k)
          $toRemove=@(); foreach($sk in $db.sessions.Keys){ if($db.sessions[$sk] -eq $k){ $toRemove += $sk } }; foreach($sk in $toRemove){ $db.sessions.Remove($sk) }
          if($db.bans.ContainsKey($k)){ $db.bans.Remove($k) }; if($db.mutes.ContainsKey($k)){ $db.mutes.Remove($k) }; Save-Db $db; Send-Json $ctx @{success=$true}; continue
        }
        if ($path -eq '/api/admin/add-news' -and $method -eq 'POST') {
          $title=[string]$body.title; $content=[string]$body.content; $image=[string]$body.image
          if ([string]::IsNullOrWhiteSpace($title) -or [string]::IsNullOrWhiteSpace($content)) { Send-Json $ctx @{error='Title and content are required'} 400; continue }
          $id = 1; foreach($n in $db.news){ if([int]$n.id -ge $id){ $id=[int]$n.id+1 } }
          $post = @{ id=$id; title=$title; content=$content; image=$image; createdAt=(Get-Date).ToString('o'); author=@{ username=$user.username; avatar=$user.avatar; banner=$user.banner; color=$user.color1; role=$user.role; badges=@() }; votes=@{ upvotes=0; downvotes=0 }; myVote=$null }
          $db.news = @($post) + @($db.news); Save-Db $db; Send-Json $ctx @{success=$true; post=$post}; continue
        }
        if ($path -eq '/api/admin/delete-news' -and $method -eq 'POST') {
          $id=[int]$body.id; $db.news = @($db.news | Where-Object { [int]$_.id -ne $id }); Save-Db $db; Send-Json $ctx @{success=$true}; continue
        }
        if ($path -eq '/api/admin/add-credit' -and $method -eq 'POST') {
          $name=[string]$body.name; $role=[string]$body.role; $desc=[string]$body.description; $pfp=[string]$body.pfp
          if ([string]::IsNullOrWhiteSpace($name)) { Send-Json $ctx @{error='Name required'} 400; continue }
          $credit=@{ name=$name; role=$role; description=$desc; pfp=$pfp; username=$name }
          $db.credits += ,$credit; Save-Db $db; Send-Json $ctx @{success=$true; credit=$credit}; continue
        }
        if ($path -eq '/api/admin/delete-credit' -and $method -eq 'POST') {
          $idx=[int]$body.index; $new=@(); for($i=0;$i -lt $db.credits.Count;$i++){ if($i -ne $idx){ $new += ,$db.credits[$i] } }; $db.credits=$new; Save-Db $db; Send-Json $ctx @{success=$true}; continue
        }
        Send-Json $ctx @{ error='Unknown admin endpoint' } 404; continue
      }

      # TRADING (simple)
      if ($path -eq '/api/trading/trades' -and $method -eq 'GET') {
        $user = Get-UserFromRequest $db $req; if (-not $user) { Send-Json $ctx @{error='Unauthorized'} 401; continue }
        $mine=@(); foreach($t in $db.trades){ if($t.from -eq $user.username -or $t.to -eq $user.username){ $mine += ,$t } }
        Send-Json $ctx @{ trades=$mine }; continue
      }
      if ($path -eq '/api/trading/create' -and $method -eq 'POST') {
        $user = Get-UserFromRequest $db $req; if (-not $user) { Send-Json $ctx @{error='Unauthorized'} 401; continue }
        $body=Read-BodyJson $req; $toName=Normalize-Name $body.to; $giveBlook=Normalize-Name $body.giveBlook; $wantBlook=Normalize-Name $body.wantBlook
        $giveAmount=[int]$body.giveAmount; if($giveAmount -le 0){$giveAmount=1}; $wantAmount=[int]$body.wantAmount; if($wantAmount -le 0){$wantAmount=1}
        $toKey=Name-Key $toName; if (-not $db.users.ContainsKey($toKey)) { Send-Json $ctx @{error='Target user not found'} 404; continue }
        if ($toKey -eq (Name-Key $user.username)) { Send-Json $ctx @{error='Cannot trade with yourself'} 400; continue }
        if ([string]::IsNullOrWhiteSpace($giveBlook) -or [string]::IsNullOrWhiteSpace($wantBlook)) { Send-Json $ctx @{error='giveBlook and wantBlook required'} 400; continue }
        $from=Ensure-UserShape $db.users[(Name-Key $user.username)]; $have=0; if($from.blooks -and $from.blooks.ContainsKey($giveBlook)){ $have=[int]$from.blooks[$giveBlook] }
        if ($have -lt $giveAmount) { Send-Json $ctx @{error='You do not have enough of that blook to offer.'} 400; continue }
        $trade=@{ id=[int]$db.nextTradeId; from=$from.username; to=$db.users[$toKey].username; giveBlook=$giveBlook; giveAmount=$giveAmount; wantBlook=$wantBlook; wantAmount=$wantAmount; status='pending'; createdAt=(Get-Date).ToString('o') }
        $db.nextTradeId=[int]$db.nextTradeId+1; $db.trades += ,$trade; Save-Db $db; Send-Json $ctx @{success=$true; trade=$trade}; continue
      }
      if ($path -eq '/api/trading/accept' -and $method -eq 'POST') {
        $user = Get-UserFromRequest $db $req; if (-not $user) { Send-Json $ctx @{error='Unauthorized'} 401; continue }
        $body=Read-BodyJson $req; $id=[int]$body.id; $trade=$null; foreach($t in $db.trades){ if([int]$t.id -eq $id){ $trade=$t; break } }
        if (-not $trade) { Send-Json $ctx @{error='Trade not found'} 404; continue }
        if ($trade.status -ne 'pending') { Send-Json $ctx @{error='Trade is not pending'} 400; continue }
        if ((Name-Key $trade.to) -ne (Name-Key $user.username)) { Send-Json $ctx @{error='Only recipient can accept'} 403; continue }
        $fromKey=Name-Key $trade.from; $toKey=Name-Key $trade.to
        if (-not $db.users.ContainsKey($fromKey) -or -not $db.users.ContainsKey($toKey)) { Send-Json $ctx @{error='User missing'} 404; continue }
        $fromU=Ensure-UserShape $db.users[$fromKey]; $toU=Ensure-UserShape $db.users[$toKey]
        $fromHas=0; if($fromU.blooks.ContainsKey($trade.giveBlook)){ $fromHas=[int]$fromU.blooks[$trade.giveBlook] }
        $toHas=0; if($toU.blooks.ContainsKey($trade.wantBlook)){ $toHas=[int]$toU.blooks[$trade.wantBlook] }
        if ($fromHas -lt [int]$trade.giveAmount) { $trade.status='failed'; Save-Db $db; Send-Json $ctx @{error='Sender no longer has offered blooks'} 400; continue }
        if ($toHas -lt [int]$trade.wantAmount) { Send-Json $ctx @{error='You do not have requested blooks'} 400; continue }
        $fromU.blooks[$trade.giveBlook] = $fromHas - [int]$trade.giveAmount; if([int]$fromU.blooks[$trade.giveBlook] -le 0){ $fromU.blooks.Remove($trade.giveBlook) }
        $curWant=0; if($fromU.blooks.ContainsKey($trade.wantBlook)){ $curWant=[int]$fromU.blooks[$trade.wantBlook] }; $fromU.blooks[$trade.wantBlook]=$curWant+[int]$trade.wantAmount
        $toU.blooks[$trade.wantBlook] = $toHas - [int]$trade.wantAmount; if([int]$toU.blooks[$trade.wantBlook] -le 0){ $toU.blooks.Remove($trade.wantBlook) }
        $curGive=0; if($toU.blooks.ContainsKey($trade.giveBlook)){ $curGive=[int]$toU.blooks[$trade.giveBlook] }; $toU.blooks[$trade.giveBlook]=$curGive+[int]$trade.giveAmount
        $db.users[$fromKey]=$fromU; $db.users[$toKey]=$toU; $trade.status='accepted'; $trade.acceptedAt=(Get-Date).ToString('o'); Save-Db $db; Send-Json $ctx @{success=$true; trade=$trade}; continue
      }
      if (($path -eq '/api/trading/decline' -or $path -eq '/api/trading/cancel') -and $method -eq 'POST') {
        $user = Get-UserFromRequest $db $req; if (-not $user) { Send-Json $ctx @{error='Unauthorized'} 401; continue }
        $body=Read-BodyJson $req; $id=[int]$body.id; $trade=$null; foreach($t in $db.trades){ if([int]$t.id -eq $id){ $trade=$t; break } }
        if (-not $trade) { Send-Json $ctx @{error='Trade not found'} 404; continue }
        if ($trade.status -ne 'pending') { Send-Json $ctx @{error='Trade is not pending'} 400; continue }
        $me=Name-Key $user.username; if($me -ne (Name-Key $trade.from) -and $me -ne (Name-Key $trade.to)) { Send-Json $ctx @{error='Not your trade'} 403; continue }
        $trade.status = if($path -eq '/api/trading/cancel'){ 'cancelled' } else { 'declined' }; Save-Db $db; Send-Json $ctx @{success=$true; trade=$trade}; continue
      }

      # Basic API stubs the frontend expects
      if ($path -eq '/api') { Send-Json $ctx @{ ok=$true; name='blacket-local-backend' }; continue }
      if ($path -eq '/api/users/read-rules' -and ($method -eq 'PATCH' -or $method -eq 'POST')) {
        $u = Get-UserFromRequest $db $req
        if ($u) { $u.readRules = $true; $db.users[(Name-Key $u.username)] = $u; Save-Db $db }
        Send-Json $ctx @{ success=$true }; continue
      }
      if ($path -eq '/api/friends') { Send-Json $ctx @{ friends=@(); friendedBy=@(); blocked=@() }; continue }
      if ($path -like '/api/friends/*') { Send-Json $ctx @{ success=$true }; continue }
      if ($path -eq '/api/data/products') { Send-Json $ctx @{ products=@() }; continue }
      if ($path -eq '/api/data/subscriptions') { Send-Json $ctx @{ subscriptions=@() }; continue }
      if ($path -eq '/api/data/boosters') { Send-Json $ctx @{ boosters=@() }; continue }
      if ($path -like '/api/data/*') {
        $key = [System.Uri]::UnescapeDataString(($path.TrimEnd('/').Split('/')[-1]))
        switch ($key) {
          'weeklyShop' { Send-Json $ctx @{ items=@() } ; break }
          'fonts' { Send-Json $ctx @() ; break }
          'credits' { Send-Json $ctx $db.credits ; break }
          'news' { Send-Json $ctx $db.news ; break }
          'resources' { Send-Json $ctx @() ; break }
          'badges' { Send-Json $ctx @() ; break }
          'banners' { Send-Json $ctx @() ; break }
          'blooks' { Send-Json $ctx @() ; break }
          'emojis' { Send-Json $ctx @() ; break }
          'items' { Send-Json $ctx @() ; break }
          'item-shop' { Send-Json $ctx @() ; break }
          'packs' { Send-Json $ctx @() ; break }
          'rarities' { Send-Json $ctx @() ; break }
          'titles' { Send-Json $ctx @() ; break }
          'spinny-wheels' { Send-Json $ctx @() ; break }
          default { Send-Json $ctx @() }
        }
        continue
      }
      if ($path -eq '/api/leaderboard') { Send-Json $ctx @{ leaderboard=@() }; continue }
      if ($path -eq '/api/news') { Send-Json $ctx $db.news; continue }
      if ($path -like '/api/news/*') {
        $parts = $path.Trim('/').Split('/')
        # /api/news/{id} or /api/news/{id}/vote
        if ($parts.Length -ge 3) {
          $id = 0; [void][int]::TryParse($parts[2], [ref]$id)
          $post = $null; foreach($n in $db.news){ if([int]$n.id -eq $id){ $post=$n; break } }
          if ($parts.Length -eq 4 -and $parts[3] -eq 'vote') {
            if (-not $post) { Send-Json $ctx @{ error='Not found' } 404; continue }
            $user = Get-UserFromRequest $db $req
            if (-not $user) { Send-Json $ctx @{ error='Unauthorized' } 401; continue }
            if (-not $post.ContainsKey('votes')) { $post.votes = @{ upvotes=0; downvotes=0 } }
            if (-not $post.ContainsKey('voters')) { $post.voters = @{} }
            $uk = Name-Key $user.username
            $prev = $null; if ($post.voters.ContainsKey($uk)) { $prev = $post.voters[$uk] }
            if ($method -eq 'DELETE') {
              if ($prev -eq $true) { $post.votes.upvotes = [Math]::Max(0,[int]$post.votes.upvotes - 1) }
              elseif ($prev -eq $false) { $post.votes.downvotes = [Math]::Max(0,[int]$post.votes.downvotes - 1) }
              if ($post.voters.ContainsKey($uk)) { $post.voters.Remove($uk) }
              $post.myVote = $null
              Save-Db $db; Send-Json $ctx @{ success=$true; post=$post }; continue
            }
            $body = Read-BodyJson $req
            $vote = $null
            if ($null -ne $body -and $body.PSObject.Properties.Name -contains 'vote') { $vote = [bool]$body.vote }
            elseif ($null -ne $body -and $body.PSObject.Properties.Name -contains 'upvote') { $vote = [bool]$body.upvote }
            if ($null -eq $vote) { Send-Json $ctx @{ error='vote required' } 400; continue }
            # remove previous
            if ($prev -eq $true) { $post.votes.upvotes = [Math]::Max(0,[int]$post.votes.upvotes - 1) }
            elseif ($prev -eq $false) { $post.votes.downvotes = [Math]::Max(0,[int]$post.votes.downvotes - 1) }
            # apply new
            if ($vote -eq $true) { $post.votes.upvotes = [int]$post.votes.upvotes + 1 } else { $post.votes.downvotes = [int]$post.votes.downvotes + 1 }
            $post.voters[$uk] = $vote
            $post.myVote = $vote
            Save-Db $db; Send-Json $ctx @{ success=$true; post=$post }; continue
          }
          if ($post) { Send-Json $ctx $post } else { Send-Json $ctx @{ error='Not found' } 404 }
          continue
        }
        Send-Json $ctx $db.news; continue
      }
      if ($path -eq '/api/market/open-pack' -and $method -eq 'POST') { Send-Json $ctx @{ blook=@{ id=1; name='Mock Blook'; rarity='Common' }; isNew=$true; tokens=499 }; continue }
      if ($path -eq '/api/giveaways/count') { Send-Json $ctx @{ count=0 }; continue }
      if ($path -eq '/api/giveaways') { Send-Json $ctx @{ giveaways=@() }; continue }
      if ($path -eq '/api/auctions') { Send-Json $ctx @{ auctions=@() }; continue }
      if ($path -like '/api/stripe/*') { Send-Json $ctx @{ success=$true; products=@(); subscriptions=@(); stores=@(); url='' }; continue }
      if ($path -like '/api/discord/*') { Send-Json $ctx @{ success=$true; url='' }; continue }
      if ($path -like '/api/settings*' -or $path -like '/api/cosmetics*' -or $path -like '/api/b2/*' -or $path -like '/api/referral*') { Send-Json $ctx @{ success=$true }; continue }
      if ($path -like '/api/chat*') {
        if ($method -eq 'POST') {
          $u = Get-UserFromRequest $db $req
          if ($u -and $u.mutedUntil) { try { $until=[DateTimeOffset]::Parse([string]$u.mutedUntil); if($until -gt [DateTimeOffset]::UtcNow){ Send-Json $ctx @{ error=('Muted until ' + $u.mutedUntil) } 403; continue } } catch {} }
        }
        Send-Json $ctx @{ success=$true; messages=@() }; continue
      }
      if ($path.StartsWith('/api/')) { if ($method -eq 'GET') { Send-Json $ctx @{} } else { Send-Json $ctx @{ success=$true } }; continue }

      # Static files
      $rel = $path.TrimStart('/'); if ([string]::IsNullOrWhiteSpace($rel)) { $rel = 'index.html' }
      $full = [System.IO.Path]::GetFullPath((Join-Path $root $rel))
      $rootFull = [System.IO.Path]::GetFullPath($root)
      if (-not $full.StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) { Send-Text $ctx 'Forbidden' 403; continue }
      if (Test-Path $full -PathType Leaf) {
        $bytes = [System.IO.File]::ReadAllBytes($full)
        $cache = if ($rel -match '\.(js|css|png|jpg|jpeg|gif|svg|webp|ttf|woff2?|ogg|mp3)$') { 'public, max-age=31536000, immutable' } else { 'no-cache' }
        Send-Bytes $ctx $bytes (Get-ContentType $full) 200 $cache; continue
      }
      $index = Join-Path $root 'index.html'
      if (Test-Path $index -PathType Leaf) { $bytes=[System.IO.File]::ReadAllBytes($index); Send-Bytes $ctx $bytes 'text/html; charset=utf-8' 200 'no-cache'; continue }
      Send-Text $ctx 'Not found' 404
    } catch {
      try {
        $msg = [System.Text.Encoding]::UTF8.GetBytes("Server error: $($_.Exception.Message)")
        $ctx.Response.StatusCode = 500; $ctx.Response.ContentType='text/plain; charset=utf-8'; $ctx.Response.ContentLength64=$msg.Length
        $ctx.Response.OutputStream.Write($msg,0,$msg.Length); $ctx.Response.OutputStream.Close()
      } catch {}
    }
  }
}
finally { if ($listener.IsListening) { $listener.Stop() }; $listener.Close() }
