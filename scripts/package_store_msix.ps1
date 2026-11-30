# Builds the Microsoft Store package. The Store only treats it as an UPDATE of the existing
# "Oganesson TakeNotes" app when Identity Name and Publisher match Partner Center
# (Product management > Product identity). Pass them once; they are saved in
# installer/store-identity.json and reused, and a different identity is refused.
param(
    [string]$IdentityName,
    [string]$Publisher,
    [string]$PublisherDisplayName,
    [string]$DisplayName = 'Oganesson TakeNotes',
    [switch]$NoPub
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot

$identityFile = Join-Path $root 'installer\store-identity.json'
$saved = if (Test-Path $identityFile) { Get-Content $identityFile -Raw | ConvertFrom-Json } else { $null }
foreach ($key in 'IdentityName', 'Publisher', 'PublisherDisplayName') {
    $given = Get-Variable $key -ValueOnly
    $known = if ($saved) { $saved.$key } else { $null }
    if ($given -and $known -and $given -ne $known) {
        throw "$key '$given' differs from the Store app's '$known' ($identityFile). The Store would create a new app instead of updating it."
    }
    if (!$given) { Set-Variable $key $known }
    if (!(Get-Variable $key -ValueOnly)) {
        throw "Missing -$key (Partner Center > Product identity). It is saved after the first run."
    }
}
if (!$saved) {
    [ordered]@{
        IdentityName = $IdentityName
        Publisher = $Publisher
        PublisherDisplayName = $PublisherDisplayName
    } | ConvertTo-Json | Set-Content -LiteralPath $identityFile -Encoding utf8
}
$sdkBin = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
$makeAppx = Get-ChildItem "$sdkBin\*\x64\makeappx.exe" |
    Sort-Object { [version]$_.Directory.Parent.Name } -Descending |
    Select-Object -First 1
if (!$makeAppx) { throw 'Install the Windows SDK with MakeAppx.' }

$release = Join-Path $root 'build\windows\x64\runner\Release'
$versionLine = Select-String -Path "$root\pubspec.yaml" -Pattern '^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$'
if (!$versionLine) { throw 'Expected a Flutter version with a build number in pubspec.yaml.' }
$appVersion = $versionLine.Matches[0].Groups[1].Value
$buildNumber = $versionLine.Matches[0].Groups[2].Value
$version = "$appVersion.0"

Push-Location $root
try {
    $buildArgs = @('build', 'windows', '--release', '--dart-define=STORE_BUILD=true')
    if ($NoPub) { $buildArgs += '--no-pub' }
    flutter @buildArgs
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows Store build failed.' }
} finally {
    Pop-Location
}
if ((Get-Item "$release\Oganesson.exe").VersionInfo.ProductVersion -ne "$appVersion+$buildNumber") {
    throw 'The Windows binary version does not match pubspec.yaml.'
}

$stage = Join-Path $env:TEMP ("oganesson-msix-" + [guid]::NewGuid())
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    Copy-Item "$release\*" $stage -Recurse
    $assets = New-Item -ItemType Directory -Path "$stage\StoreAssets"
    Add-Type -AssemblyName System.Drawing
    $icon = [Drawing.Image]::FromFile("$root\assets\icon\icon.png")
    try {
        foreach ($size in 44, 50, 150) {
            $logo = [Drawing.Bitmap]::new($icon, $size, $size)
            try {
                $logo.Save("$assets\Logo$size.png", [Drawing.Imaging.ImageFormat]::Png)
            } finally {
                $logo.Dispose()
            }
        }
    } finally {
        $icon.Dispose()
    }

    $name = [Security.SecurityElement]::Escape($IdentityName)
    $subject = [Security.SecurityElement]::Escape($Publisher)
    $publisherLabel = [Security.SecurityElement]::Escape($PublisherDisplayName)
    $title = [Security.SecurityElement]::Escape($DisplayName)
    @"
<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
         xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
         xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities"
         IgnorableNamespaces="uap rescap">
  <Identity Name="$name" Publisher="$subject" Version="$version" ProcessorArchitecture="x64" />
  <Properties>
    <DisplayName>$title</DisplayName>
    <PublisherDisplayName>$publisherLabel</PublisherDisplayName>
    <Logo>StoreAssets\Logo50.png</Logo>
  </Properties>
  <Dependencies>
    <TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.19041.0" MaxVersionTested="10.0.26100.0" />
    <PackageDependency Name="Microsoft.VCLibs.140.00.UWPDesktop" Publisher="CN=Microsoft Corporation, O=Microsoft Corporation, L=Redmond, S=Washington, C=US" MinVersion="14.0.0.0" />
  </Dependencies>
  <Resources>
    <Resource Language="en-US" />
    <Resource Language="es-ES" />
  </Resources>
  <Applications>
    <Application Id="Oganesson" Executable="Oganesson.exe" EntryPoint="Windows.FullTrustApplication">
      <uap:VisualElements DisplayName="$title" Description="$title" BackgroundColor="transparent"
                          Square44x44Logo="StoreAssets\Logo44.png" Square150x150Logo="StoreAssets\Logo150.png" />
    </Application>
  </Applications>
  <Capabilities>
    <rescap:Capability Name="runFullTrust" />
  </Capabilities>
</Package>
"@ | Set-Content -LiteralPath "$stage\AppxManifest.xml" -Encoding utf8

    New-Item -ItemType Directory -Path $dist -Force | Out-Null
    $package = Join-Path $dist "Oganesson-$version-x64.msix"
    & $makeAppx.FullName pack /d $stage /p $package /o
    if ($LASTEXITCODE -ne 0) { throw 'MakeAppx could not create the Store package.' }
    Get-Item -LiteralPath $package
} finally {
    if ((Resolve-Path -LiteralPath $stage).Path -eq $stage) {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}
