# Claude-GLM PowerShell Installer for Windows
# Works without admin rights, installs to user's profile directory
#
# Usage with parameters when downloading:
#   Test error reporting:
#     $env:CLAUDE_GLM_TEST_ERROR=1; iwr -useb https://raw.githubusercontent.com/windysky/claude-glm-wrapper/main/install.ps1 | iex; $env:CLAUDE_GLM_TEST_ERROR=$null
#
#   Enable debug mode:
#     $env:CLAUDE_GLM_DEBUG=1; iwr -useb https://raw.githubusercontent.com/windysky/claude-glm-wrapper/main/install.ps1 | iex; $env:CLAUDE_GLM_DEBUG=$null
#
# Usage when running locally:
#   .\install.ps1 -TestError
#   .\install.ps1 -Debug

param(
    [switch]$TestError,
    [switch]$Debug
)

# Support environment variables for parameters when using iwr | iex
if ($env:CLAUDE_GLM_TEST_ERROR -eq "1" -or $env:CLAUDE_GLM_TEST_ERROR -eq "true") {
    $TestError = $true
}
if ($env:CLAUDE_GLM_DEBUG -eq "1" -or $env:CLAUDE_GLM_DEBUG -eq "true") {
    $Debug = $true
}

# Configuration
$UserBinDir = "$env:USERPROFILE\.local\bin"
$CmdShimDir = Join-Path $env:USERPROFILE "AppData\Local\Microsoft\WindowsApps"
$Glm45ConfigDir = "$env:USERPROFILE\.claude-glm-45"
$Glm45vConfigDir = "$env:USERPROFILE\.claude-glm-45v"
$Glm45airConfigDir = "$env:USERPROFILE\.claude-glm-45-air"
$Glm46ConfigDir = "$env:USERPROFILE\.claude-glm-46"
$Glm47ConfigDir = "$env:USERPROFILE\.claude-glm-47"
$Glm5ConfigDir = "$env:USERPROFILE\.claude-glm-5"
$Glm5tConfigDir = "$env:USERPROFILE\.claude-glm-5-turbo"
$Glm51ConfigDir = "$env:USERPROFILE\.claude-glm-51"
$Glm52ConfigDir = "$env:USERPROFILE\.claude-glm-52"
$Glm53ConfigDir = "$env:USERPROFILE\.claude-glm-53"
$Glm54ConfigDir = "$env:USERPROFILE\.claude-glm-54"
$GlmFastConfigDir = "$env:USERPROFILE\.claude-glm-fast"
$ZaiApiKey = "YOUR_ZAI_API_KEY_HERE"

# Debug logging
function Write-DebugLog {
    param([string]$Message)
    if ($Debug) {
        Write-Host "DEBUG: $Message" -ForegroundColor Gray
    }
}

# Find all existing wrapper installations
function Find-AllInstallations {
    Write-DebugLog "Searching for existing installations..."
    $locations = @(
        "$env:USERPROFILE\.local\bin",
        "$env:ProgramFiles\Claude-GLM",
        "$env:LOCALAPPDATA\Programs\claude-glm",
        "C:\Program Files\Claude-GLM"
    )

    $foundFiles = @()

    foreach ($location in $locations) {
        Write-DebugLog "Checking location: $location"
        if (Test-Path $location) {
            # Find all claude-glm*.ps1 files in this location
            try {
                $files = Get-ChildItem -Path $location -Filter "claude-glm*.ps1" -ErrorAction Stop
                foreach ($file in $files) {
                    Write-DebugLog "Found: $($file.FullName)"
                    $foundFiles += $file.FullName
                }
            } catch {
                Write-DebugLog "Could not access $location : $_"
                # Continue searching other locations
            }
        }
    }

    Write-DebugLog "Total installations found: $($foundFiles.Count)"
    return $foundFiles
}

# Clean up old wrapper installations
function Remove-OldWrappers {
    $currentLocation = $UserBinDir
    $allWrappers = Find-AllInstallations

    if ($allWrappers.Count -eq 0) {
        return
    }

    # Separate current location files from old ones
    $oldWrappers = @()
    $currentWrappers = @()

    foreach ($wrapper in $allWrappers) {
        if ($wrapper -like "$currentLocation*") {
            $currentWrappers += $wrapper
        } else {
            $oldWrappers += $wrapper
        }
    }

    # If no old wrappers found, nothing to clean
    if ($oldWrappers.Count -eq 0) {
        return
    }

    Write-Host ""
    Write-Host "SEARCH: Found existing wrappers in multiple locations:"
    Write-Host ""

    foreach ($wrapper in $oldWrappers) {
        Write-Host "  REMOVED: $wrapper (old location)"
    }

    if ($currentWrappers.Count -gt 0) {
        foreach ($wrapper in $currentWrappers) {
            Write-Host "  OK: $wrapper (current location)"
        }
    }

    Write-Host ""
    $cleanupChoice = Read-Host "Would you like to clean up old installations? (y/n)"

    if ($cleanupChoice -eq "y" -or $cleanupChoice -eq "Y") {
        Write-Host ""
        Write-Host "Removing old wrappers..."
        foreach ($wrapper in $oldWrappers) {
            try {
                Remove-Item -Path $wrapper -Force -ErrorAction Stop
                Write-Host "  OK: Removed: $wrapper"
            } catch {
                Write-Host "  WARNING: Could not remove: $wrapper (permission denied)"
            }
        }
        Write-Host ""
        Write-Host "OK: Cleanup complete!"
    } else {
        Write-Host ""
        Write-Host "WARNING: Skipping cleanup. Old wrappers may interfere with the new installation."
        Write-Host "   You may want to manually remove them later."
    }

    Write-Host ""
}

# Setup user bin directory and add to PATH
function Setup-UserBin {
    # Create user bin directory
    if (-not (Test-Path $UserBinDir)) {
        New-Item -ItemType Directory -Path $UserBinDir -Force | Out-Null
    }

    # Check if PATH includes user bin
    $currentPath = [Environment]::GetEnvironmentVariable("PATH", "User")
    if ($currentPath -notlike "*$UserBinDir*") {
        Write-Host "INFO: Adding $UserBinDir to PATH..."

        # Add to user PATH
        $newPath = if ($currentPath) { "$currentPath;$UserBinDir" } else { $UserBinDir }
        [Environment]::SetEnvironmentVariable("PATH", $newPath, "User")

        # Update current session PATH
        $env:PATH = "$env:PATH;$UserBinDir"

        Write-Host ""
        Write-Host "WARNING: IMPORTANT: PATH has been updated for future sessions."
        Write-Host "   For this session, restart PowerShell or run: `$env:PATH += ';$UserBinDir'"
        Write-Host ""
    }
}

function Test-UserBinInPath {
    if ($env:PATH -notlike "*$UserBinDir*") {
        Write-Host "WARNING: $UserBinDir is not in PATH for this session."
        Write-Host "   Restart PowerShell or run: `$env:PATH += ';$UserBinDir'"
        Write-Host ""
    }
}
# Add aliases to PowerShell profile
function Add-PowerShellAliases {
    # Ensure profile exists
    if (-not (Test-Path $PROFILE)) {
        $profileDir = Split-Path $PROFILE
        if (-not (Test-Path $profileDir)) {
            New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
        }
        New-Item -ItemType File -Path $PROFILE -Force | Out-Null
    }

    # Read current profile
    $profileContent = @()
    if (Test-Path $PROFILE) {
        try {
            $profileContent = Get-Content $PROFILE -ErrorAction Stop
            $lineCount = $profileContent.Count
            Write-DebugLog "Read existing profile with $lineCount lines"
        } catch {
            Write-DebugLog "Could not read profile: $_"
            $profileContent = @()
        }
    }

    # Remove old aliases if they exist.
    # User-curated claude aliases are preserved by default; ONLY auto-installed claude
    # aliases from the legacy wrapper version are scrubbed via fingerprint detection
    # (presence of 'function ccdDd' AND 'function claudeDd' self-references).
    $hasCcdDdFunction = @($profileContent | Where-Object { $_ -match '^\s*function\s+ccdDd\b' }).Count -gt 0
    $hasClaudeDdFunction = @($profileContent | Where-Object { $_ -match '^\s*function\s+claudeDd\b' }).Count -gt 0
    $legacyClaudeFingerprint = $hasCcdDdFunction -and $hasClaudeDdFunction
    if ($legacyClaudeFingerprint) {
        Write-Host "INFO: Detected legacy claude alias block from previous wrapper version - migrating."
    }

    # --- Full-line alias matching -------------------------------------------
    # A managed alias is removed ONLY when the alias NAME *and* its ENTIRE value
    # match a form this installer generates. Matching the whole line (anchored
    # ^...$) instead of a "Set-Alias NAME " prefix means a user's own alias of
    # the same name, pointing at anything else, is never touched.
    #
    # Retired names (ccg5, ccg51, ccg52, ccg45air, ccf, ccx) stay in the list on
    # purpose: a re-run must scrub aliases whose wrapper this version no longer
    # ships, or they linger pointing at a deleted script.
    $managedNames = 'ccg|ccgD|ccgDd|ccgA|ccg45|ccg45D|ccg45Dd|ccg45A|ccg45v|ccg45vD|ccg45vDd|ccg45vA|ccg45air|ccg45airD|ccg45airDd|ccg45airA|ccg46|ccg46D|ccg46Dd|ccg46A|ccg47|ccg47D|ccg47Dd|ccg47A|ccg5|ccg5D|ccg5Dd|ccg5A|ccg5t|ccg5tD|ccg5tDd|ccg5tA|ccg51|ccg51D|ccg51Dd|ccg51A|ccg52|ccg52D|ccg52Dd|ccg52A|ccg53|ccg53D|ccg53Dd|ccg53A|ccg54|ccg54D|ccg54Dd|ccg54A|ccf|ccx'
    $managedFlags = '--dangerously-skip-permissions( -d)?|--permission-mode auto'

    # The claude-glm* wrapper names a profile alias may point at: the 12 distinct
    # values this installer (and its bash sibling) has written, current and retired,
    # plus claude-glm-5.4, added with its wrapper.
    # Enumerated, NOT `claude-glm[A-Za-z0-9._-]*`: the open wildcard deleted a
    # user's own `Set-Alias ccg claude-glm-wrapper-mine`, contradicting the
    # promise above that a user's alias is never touched. `ccx` is matched exactly
    # for the same reason (the bash installer narrowed it earlier). Adding a
    # wrapper means adding it HERE and to $managedNames: a name missing from this
    # list is not scrubbed on re-run and its old alias lingers.
    $managedWrappers = 'claude-glm|claude-glm-4\.5|claude-glm-4\.5-air|claude-glm-4\.5v|claude-glm-4\.6|claude-glm-4\.7|claude-glm-5|claude-glm-5\.1|claude-glm-5\.2|claude-glm-5\.3|claude-glm-5\.4|claude-glm-5-turbo|claude-glm-fast'

    # Comment headers this installer writes, plus the two generated line shapes:
    #   Set-Alias NAME claude-glm-X
    #   function NAME { BASE --flags @args }
    $installerOwnedPatterns = @(
        "^# Claude Code Model Switcher Aliases$",
        "^# Claude-GLM Model Switcher Aliases$",
        "^# Claude Code Danger Skip Aliases$",
        "^# Claude-GLM Danger Skip Aliases$",
        "^# Claude-GLM Auto Mode Aliases$",
        "^# ccx multi-provider proxy function$",
        "^Set-Alias ($managedNames) ($managedWrappers|ccx)$",
        "^\s*function\s+($managedNames)\s*\{\s*($managedNames) ($managedFlags) @args \}\s*$",
        '^\s*function\s+ccx\b',
        '\\ccx\.ps1'
    )

    # Legacy claude alias patterns - stripped only when fingerprint detected.
    $legacyClaudePatterns = @(
        '^Set-Alias ccd ',
        '^\s*function\s+ccdD\b',
        '^\s*function\s+ccdDd\b',
        '^\s*function\s+claudeD\b',
        '^\s*function\s+claudeDd\b'
    )

    $filteredContent = $profileContent | Where-Object {
        $line = $_

        foreach ($pattern in $installerOwnedPatterns) {
            if ($line -match $pattern) { return $false }
        }

        if ($legacyClaudeFingerprint) {
            foreach ($pattern in $legacyClaudePatterns) {
                if ($line -match $pattern) { return $false }
            }
        }

        return $true
    }

    # Add new aliases
    # claude itself and any claude-only aliases are intentionally left untouched.
    $aliases = @"

# Claude-GLM Model Switcher Aliases
Set-Alias ccg claude-glm-5.4
Set-Alias ccg5t claude-glm-5-turbo
Set-Alias ccg53 claude-glm-5.3
Set-Alias ccg54 claude-glm-5.4
Set-Alias ccg47 claude-glm-4.7
Set-Alias ccg46 claude-glm-4.6
Set-Alias ccg45 claude-glm-4.5
Set-Alias ccg45v claude-glm-4.5v

# Claude-GLM Danger Skip Aliases
function ccgD { ccg --dangerously-skip-permissions @args }
function ccgDd { ccg --dangerously-skip-permissions -d @args }
function ccg45D { ccg45 --dangerously-skip-permissions @args }
function ccg45Dd { ccg45 --dangerously-skip-permissions -d @args }
function ccg45vD { ccg45v --dangerously-skip-permissions @args }
function ccg45vDd { ccg45v --dangerously-skip-permissions -d @args }
function ccg46D { ccg46 --dangerously-skip-permissions @args }
function ccg46Dd { ccg46 --dangerously-skip-permissions -d @args }
function ccg47D { ccg47 --dangerously-skip-permissions @args }
function ccg47Dd { ccg47 --dangerously-skip-permissions -d @args }
function ccg5tD { ccg5t --dangerously-skip-permissions @args }
function ccg5tDd { ccg5t --dangerously-skip-permissions -d @args }
function ccg53D { ccg53 --dangerously-skip-permissions @args }
function ccg53Dd { ccg53 --dangerously-skip-permissions -d @args }
function ccg54D { ccg54 --dangerously-skip-permissions @args }
function ccg54Dd { ccg54 --dangerously-skip-permissions -d @args }

# Claude-GLM Auto Mode Aliases
function ccgA { ccg --permission-mode auto @args }
function ccg45A { ccg45 --permission-mode auto @args }
function ccg45vA { ccg45v --permission-mode auto @args }
function ccg46A { ccg46 --permission-mode auto @args }
function ccg47A { ccg47 --permission-mode auto @args }
function ccg5tA { ccg5t --permission-mode auto @args }
function ccg53A { ccg53 --permission-mode auto @args }
function ccg54A { ccg54 --permission-mode auto @args }
"@

    $newContent = $filteredContent + $aliases
    Set-Content -Path $PROFILE -Value $newContent

    Write-Host "OK: Added aliases to PowerShell profile: $PROFILE"
}

function Remove-CcxArtifacts {
    $ccxWrapper = Join-Path $UserBinDir "ccx.ps1"
    if (Test-Path $ccxWrapper) {
        try {
            Remove-Item -Path $ccxWrapper -Force -ErrorAction Stop
            Write-DebugLog "Removed legacy ccx wrapper: $ccxWrapper"
        } catch {
            Write-DebugLog "Could not remove legacy ccx wrapper: $ccxWrapper : $_"
        }
    }

    $ccxShim = Join-Path $CmdShimDir "ccx.cmd"
    if (Test-Path $ccxShim) {
        try {
            Remove-Item -Path $ccxShim -Force -ErrorAction Stop
            Write-DebugLog "Removed legacy ccx CMD shim: $ccxShim"
        } catch {
            Write-DebugLog "Could not remove legacy ccx CMD shim: $ccxShim : $_"
        }
    }
}

function Remove-DangerSkipArtifacts {
    # No longer removing danger-skip shims -- they are actively used
}

# Validate an API key before it is embedded into wrappers and settings JSON.
# Only [A-Za-z0-9._-] is accepted: anything else (quote, backtick, $, ;,
# whitespace) can break out of the generated assignment or JSON string and run
# as code on every wrapper launch.
function Test-ZaiApiKey {
    param([string]$Key)

    if ([string]::IsNullOrEmpty($Key)) {
        return $false
    }

    # \z (absolute end of string), not $ -- in .NET regex $ also matches just
    # before a trailing newline, which would let "key`n" slip through.
    if ($Key -cnotmatch '^[A-Za-z0-9._-]+\z') {
        Write-Host ""
        Write-Host "ERROR: API key contains unexpected characters." -ForegroundColor Red
        Write-Host "   Allowed: letters, digits, dot (.), underscore (_), hyphen (-)" -ForegroundColor Yellow
        Write-Host "   The key was NOT saved and no files were changed." -ForegroundColor Yellow
        Write-Host "   Re-run the installer and paste the key exactly as shown at:" -ForegroundColor Yellow
        Write-Host "   https://z.ai/manage-apikey/apikey-list" -ForegroundColor Yellow
        Write-Host ""
        return $false
    }

    return $true
}

function Get-ExistingZaiApiKey {
    $wrapperPaths = @(
        (Join-Path $UserBinDir "claude-glm-5.4.ps1"),
        (Join-Path $UserBinDir "claude-glm-5.3.ps1"),
        (Join-Path $UserBinDir "claude-glm-5.2.ps1"),
        (Join-Path $UserBinDir "claude-glm-5.1.ps1"),
        (Join-Path $UserBinDir "claude-glm-5-turbo.ps1"),
        (Join-Path $UserBinDir "claude-glm.ps1"),
        (Join-Path $UserBinDir "claude-glm-4.7.ps1"),
        (Join-Path $UserBinDir "claude-glm-4.6.ps1"),
        (Join-Path $UserBinDir "claude-glm-4.5v.ps1"),
        (Join-Path $UserBinDir "claude-glm-4.5-air.ps1"),
        (Join-Path $UserBinDir "claude-glm-4.5.ps1"),
        (Join-Path $UserBinDir "claude-glm-fast.ps1")
    )

    foreach ($path in $wrapperPaths) {
        if (Test-Path $path) {
            $content = Get-Content $path -Raw -ErrorAction SilentlyContinue
            if ($content -match 'ANTHROPIC_AUTH_TOKEN\s*=\s*"([^"]+)"') {
                $key = $matches[1]
                if ($key -and $key -ne "YOUR_ZAI_API_KEY_HERE") {
                    return $key
                }
            }
        }
    }

    $settingsPaths = @(
        (Join-Path $Glm54ConfigDir "settings.json"),
        (Join-Path $Glm53ConfigDir "settings.json"),
        (Join-Path $Glm52ConfigDir "settings.json"),
        (Join-Path $Glm51ConfigDir "settings.json"),
        (Join-Path $Glm5tConfigDir "settings.json"),
        (Join-Path $Glm5ConfigDir "settings.json"),
        (Join-Path $Glm47ConfigDir "settings.json"),
        (Join-Path $Glm46ConfigDir "settings.json"),
        (Join-Path $Glm45vConfigDir "settings.json"),
        (Join-Path $Glm45airConfigDir "settings.json"),
        (Join-Path $Glm45ConfigDir "settings.json"),
        (Join-Path $GlmFastConfigDir "settings.json")
    )

    foreach ($path in $settingsPaths) {
        if (Test-Path $path) {
            $content = Get-Content $path -Raw -ErrorAction SilentlyContinue
            if ($content -match '"ANTHROPIC_AUTH_TOKEN"\s*:\s*"([^"]+)"') {
                $key = $matches[1]
                if ($key -and $key -ne "YOUR_ZAI_API_KEY_HERE") {
                    return $key
                }
            }
        }
    }

    return $null
}

# Restrict a key-bearing file so only the current user can read it.
# Mirrors the chmod 600/700 hardening install.sh applies on the Unix side.
# Inheritance is disabled and every inherited/explicit rule dropped, leaving a
# single FullControl ACE for the installing user. A failure (exotic filesystem,
# redirected network home) warns rather than aborting the install.
function Protect-KeyFile {
    param([string]$Path)

    try {
        $acl = Get-Acl -Path $Path -ErrorAction Stop
        $acl.SetAccessRuleProtection($true, $false)
        foreach ($existingRule in @($acl.Access)) {
            [void]$acl.RemoveAccessRule($existingRule)
        }
        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
        $rule = New-Object System.Security.AccessControl.FileSystemAccessRule($identity, "FullControl", "Allow")
        $acl.SetAccessRule($rule)
        Set-Acl -Path $Path -AclObject $acl -ErrorAction Stop
    } catch {
        Write-Host "WARNING: Could not restrict permissions on $Path" -ForegroundColor Yellow
    }
}

# Wrapper-side settings.json write + ACL hardening.
# A generated wrapper is a standalone script and cannot call Protect-KeyFile,
# so the same logic is emitted inline into every wrapper. Defined once here and
# spliced into each wrapper's content array as a single pre-joined string -- an
# array literal does NOT flatten a nested array, so an unjoined array would be
# stringified as "System.Object[]" by the outer -join.
# This block runs on EVERY wrapper launch, not just at install time.
$WrapperSettingsWriteBlock = @(
    '$settingsPath = Join-Path $env:CLAUDE_HOME "settings.json"',
    'Set-Content -Path $settingsPath -Value $settingsJson -Encoding UTF8',
    '',
    '# Restrict settings.json to the current user only (it holds the API key)',
    'try {',
    '    $acl = Get-Acl -Path $settingsPath -ErrorAction Stop',
    '    $acl.SetAccessRuleProtection($true, $false)',
    '    foreach ($existingRule in @($acl.Access)) {',
    '        [void]$acl.RemoveAccessRule($existingRule)',
    '    }',
    '    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name',
    '    $rule = New-Object System.Security.AccessControl.FileSystemAccessRule($identity, "FullControl", "Allow")',
    '    $acl.SetAccessRule($rule)',
    '    Set-Acl -Path $settingsPath -AclObject $acl -ErrorAction Stop',
    '} catch {',
    '    Write-Host "WARNING: Could not restrict permissions on $settingsPath" -ForegroundColor Yellow',
    '}'
) -join "`n"

# Create the GLM-5-Turbo wrapper
function New-ClaudeGlm5tWrapper {
    $wrapperPath = Join-Path $UserBinDir "claude-glm-5-turbo.ps1"

    $wrapperContent = @(
        '# Claude-GLM-5-Turbo - Claude Code with Z.AI GLM-5-Turbo',
        '',
        '# Set Z.AI environment variables',
        '$env:ANTHROPIC_BASE_URL = "https://api.z.ai/api/anthropic"',
        "`$env:ANTHROPIC_AUTH_TOKEN = `"$ZaiApiKey`"",
        '$env:ANTHROPIC_DEFAULT_OPUS_MODEL = "glm-5-turbo"',
        '$env:ANTHROPIC_DEFAULT_SONNET_MODEL = "glm-5-turbo"',
        '$env:ANTHROPIC_DEFAULT_HAIKU_MODEL = "glm-4.7"',
        '',
        '# Use custom config directory to avoid conflicts',
        "`$env:CLAUDE_HOME = `"$Glm5tConfigDir`"",
        '',
        '# Create config directory if it doesn''t exist',
        'if (-not (Test-Path $env:CLAUDE_HOME)) {',
        '    New-Item -ItemType Directory -Path $env:CLAUDE_HOME -Force | Out-Null',
        '}',
        '',
        '# Create/update settings file with GLM configuration',
        '$settingsJson = "{`"env`":{`"ANTHROPIC_BASE_URL`":`"https://api.z.ai/api/anthropic`",`"ANTHROPIC_AUTH_TOKEN`":`"' + $ZaiApiKey + '`",`"ANTHROPIC_DEFAULT_OPUS_MODEL`":`"glm-5-turbo`",`"ANTHROPIC_DEFAULT_SONNET_MODEL`":`"glm-5-turbo`",`"ANTHROPIC_DEFAULT_HAIKU_MODEL`":`"glm-4.7`"}}"',
        $WrapperSettingsWriteBlock,
        '',
        '# Launch Claude Code with custom config',
        'Write-Host "TURBO: Starting Claude Code with GLM-5-Turbo..."',
        'Write-Host "CONFIG: Config directory: $env:CLAUDE_HOME"',
        'Write-Host ""',
        '',
        '# Check if claude exists',
        'if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {',
        '    Write-Host "ERROR: ''claude'' command not found!"',
        '    Write-Host "Please ensure Claude Code is installed and in your PATH"',
        '    exit 1',
        '}',
        '',
        '# Run the actual claude command',
        '& claude $args'
    ) -join "`n"

    Set-Content -Path $wrapperPath -Value $wrapperContent
    Protect-KeyFile -Path $wrapperPath
    Write-Host "OK: Installed claude-glm-5-turbo at $wrapperPath" -ForegroundColor Green
}

# Create the GLM-4.7 wrapper
function New-ClaudeGlm47Wrapper {
    $wrapperPath = Join-Path $UserBinDir "claude-glm-4.7.ps1"

    # Build wrapper content using array and join to avoid nested here-strings
    $wrapperContent = @(
        '# Claude-GLM-4.7 - Claude Code with Z.AI GLM-4.7 (Standard Model)',
        '',
        '# Set Z.AI environment variables',
        '$env:ANTHROPIC_BASE_URL = "https://api.z.ai/api/anthropic"',
        "`$env:ANTHROPIC_AUTH_TOKEN = `"$ZaiApiKey`"",
        '$env:ANTHROPIC_DEFAULT_OPUS_MODEL = "glm-4.7"',
        '$env:ANTHROPIC_DEFAULT_SONNET_MODEL = "glm-4.7"',
        '$env:ANTHROPIC_DEFAULT_HAIKU_MODEL = "glm-4.7"',
        '',
        '# Use custom config directory to avoid conflicts',
        "`$env:CLAUDE_HOME = `"$Glm47ConfigDir`"",
        '',
        '# Create config directory if it doesn''t exist',
        'if (-not (Test-Path $env:CLAUDE_HOME)) {',
        '    New-Item -ItemType Directory -Path $env:CLAUDE_HOME -Force | Out-Null',
        '}',
        '',
        '# Create/update settings file with GLM configuration',
        '$settingsJson = "{`"env`":{`"ANTHROPIC_BASE_URL`":`"https://api.z.ai/api/anthropic`",`"ANTHROPIC_AUTH_TOKEN`":`"' + $ZaiApiKey + '`",`"ANTHROPIC_DEFAULT_OPUS_MODEL`":`"glm-4.7`",`"ANTHROPIC_DEFAULT_SONNET_MODEL`":`"glm-4.7`",`"ANTHROPIC_DEFAULT_HAIKU_MODEL`":`"glm-4.7`"}}"',
        $WrapperSettingsWriteBlock,
        '',
        '# Launch Claude Code with custom config',
        'Write-Host "LAUNCH: Starting Claude Code with GLM-4.7 (Standard Model)..."',
        'Write-Host "CONFIG: Config directory: $env:CLAUDE_HOME"',
        'Write-Host ""',
        '',
        '# Check if claude exists',
        'if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {',
        '    Write-Host "ERROR: ''claude'' command not found!"',
        '    Write-Host "Please ensure Claude Code is installed and in your PATH"',
        '    exit 1',
        '}',
        '',
        '# Run the actual claude command',
        '& claude $args'
    ) -join "`n"

    Set-Content -Path $wrapperPath -Value $wrapperContent
    Protect-KeyFile -Path $wrapperPath
    Write-Host "OK: Installed claude-glm-4.7 at $wrapperPath" -ForegroundColor Green
}

# Create the GLM-4.5 wrapper
function New-ClaudeGlm45Wrapper {
    $wrapperPath = Join-Path $UserBinDir "claude-glm-4.5.ps1"

    $wrapperContent = @(
        '# Claude-GLM-4.5 - Claude Code with Z.AI GLM-4.5',
        '',
        '# Set Z.AI environment variables',
        '$env:ANTHROPIC_BASE_URL = "https://api.z.ai/api/anthropic"',
        "`$env:ANTHROPIC_AUTH_TOKEN = `"$ZaiApiKey`"",
        '$env:ANTHROPIC_DEFAULT_OPUS_MODEL = "glm-4.5"',
        '$env:ANTHROPIC_DEFAULT_SONNET_MODEL = "glm-4.5"',
        '$env:ANTHROPIC_DEFAULT_HAIKU_MODEL = "glm-4.7"',
        '',
        '# Use custom config directory to avoid conflicts',
        "`$env:CLAUDE_HOME = `"$Glm45ConfigDir`"",
        '',
        '# Create config directory if it doesn''t exist',
        'if (-not (Test-Path $env:CLAUDE_HOME)) {',
        '    New-Item -ItemType Directory -Path $env:CLAUDE_HOME -Force | Out-Null',
        '}',
        '',
        '# Create/update settings file with GLM configuration',
        '$settingsJson = "{`"env`":{`"ANTHROPIC_BASE_URL`":`"https://api.z.ai/api/anthropic`",`"ANTHROPIC_AUTH_TOKEN`":`"' + $ZaiApiKey + '`",`"ANTHROPIC_DEFAULT_OPUS_MODEL`":`"glm-4.5`",`"ANTHROPIC_DEFAULT_SONNET_MODEL`":`"glm-4.5`",`"ANTHROPIC_DEFAULT_HAIKU_MODEL`":`"glm-4.7`"}}"',
        $WrapperSettingsWriteBlock,
        '',
        '# Launch Claude Code with custom config',
        'Write-Host "LAUNCH: Starting Claude Code with GLM-4.5..."',
        'Write-Host "CONFIG: Config directory: $env:CLAUDE_HOME"',
        'Write-Host ""',
        '',
        '# Check if claude exists',
        'if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {',
        '    Write-Host "ERROR: ''claude'' command not found!"',
        '    Write-Host "Please ensure Claude Code is installed and in your PATH"',
        '    exit 1',
        '}',
        '',
        '# Run the actual claude command',
        '& claude $args'
    ) -join "`n"

    Set-Content -Path $wrapperPath -Value $wrapperContent
    Protect-KeyFile -Path $wrapperPath
    Write-Host "OK: Installed claude-glm-4.5 at $wrapperPath" -ForegroundColor Green
}

# Create the GLM-4.5V (vision) wrapper
function New-ClaudeGlm45vWrapper {
    $wrapperPath = Join-Path $UserBinDir "claude-glm-4.5v.ps1"

    $wrapperContent = @(
        '# Claude-GLM-4.5V - Claude Code with Z.AI GLM-4.5V (Vision)',
        '',
        '# Set Z.AI environment variables',
        '$env:ANTHROPIC_BASE_URL = "https://api.z.ai/api/anthropic"',
        "`$env:ANTHROPIC_AUTH_TOKEN = `"$ZaiApiKey`"",
        '$env:ANTHROPIC_DEFAULT_OPUS_MODEL = "glm-4.5v"',
        '$env:ANTHROPIC_DEFAULT_SONNET_MODEL = "glm-4.5v"',
        '$env:ANTHROPIC_DEFAULT_HAIKU_MODEL = "glm-4.7"',
        '',
        '# Use custom config directory to avoid conflicts',
        "`$env:CLAUDE_HOME = `"$Glm45vConfigDir`"",
        '',
        '# Create config directory if it doesn''t exist',
        'if (-not (Test-Path $env:CLAUDE_HOME)) {',
        '    New-Item -ItemType Directory -Path $env:CLAUDE_HOME -Force | Out-Null',
        '}',
        '',
        '# Create/update settings file with GLM configuration',
        '$settingsJson = "{`"env`":{`"ANTHROPIC_BASE_URL`":`"https://api.z.ai/api/anthropic`",`"ANTHROPIC_AUTH_TOKEN`":`"' + $ZaiApiKey + '`",`"ANTHROPIC_DEFAULT_OPUS_MODEL`":`"glm-4.5v`",`"ANTHROPIC_DEFAULT_SONNET_MODEL`":`"glm-4.5v`",`"ANTHROPIC_DEFAULT_HAIKU_MODEL`":`"glm-4.7`"}}"',
        $WrapperSettingsWriteBlock,
        '',
        '# Launch Claude Code with custom config',
        'Write-Host "VISION: Starting Claude Code with GLM-4.5V (Vision)..."',
        'Write-Host "CONFIG: Config directory: $env:CLAUDE_HOME"',
        'Write-Host ""',
        '',
        '# Check if claude exists',
        'if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {',
        '    Write-Host "ERROR: ''claude'' command not found!"',
        '    Write-Host "Please ensure Claude Code is installed and in your PATH"',
        '    exit 1',
        '}',
        '',
        '# Run the actual claude command',
        '& claude $args'
    ) -join "`n"

    Set-Content -Path $wrapperPath -Value $wrapperContent
    Protect-KeyFile -Path $wrapperPath
    Write-Host "OK: Installed claude-glm-4.5v at $wrapperPath" -ForegroundColor Green
}

# Create the GLM-4.6 wrapper
function New-ClaudeGlm46Wrapper {
    $wrapperPath = Join-Path $UserBinDir "claude-glm-4.6.ps1"

    $wrapperContent = @(
        '# Claude-GLM-4.6 - Claude Code with Z.AI GLM-4.6',
        '',
        '# Set Z.AI environment variables',
        '$env:ANTHROPIC_BASE_URL = "https://api.z.ai/api/anthropic"',
        "`$env:ANTHROPIC_AUTH_TOKEN = `"$ZaiApiKey`"",
        '$env:ANTHROPIC_DEFAULT_OPUS_MODEL = "glm-4.6"',
        '$env:ANTHROPIC_DEFAULT_SONNET_MODEL = "glm-4.6"',
        '$env:ANTHROPIC_DEFAULT_HAIKU_MODEL = "glm-4.7"',
        '',
        '# Use custom config directory to avoid conflicts',
        "`$env:CLAUDE_HOME = `"$Glm46ConfigDir`"",
        '',
        '# Create config directory if it doesn''t exist',
        'if (-not (Test-Path $env:CLAUDE_HOME)) {',
        '    New-Item -ItemType Directory -Path $env:CLAUDE_HOME -Force | Out-Null',
        '}',
        '',
        '# Create/update settings file with GLM configuration',
        '$settingsJson = "{`"env`":{`"ANTHROPIC_BASE_URL`":`"https://api.z.ai/api/anthropic`",`"ANTHROPIC_AUTH_TOKEN`":`"' + $ZaiApiKey + '`",`"ANTHROPIC_DEFAULT_OPUS_MODEL`":`"glm-4.6`",`"ANTHROPIC_DEFAULT_SONNET_MODEL`":`"glm-4.6`",`"ANTHROPIC_DEFAULT_HAIKU_MODEL`":`"glm-4.7`"}}"',
        $WrapperSettingsWriteBlock,
        '',
        '# Launch Claude Code with custom config',
        'Write-Host "LAUNCH: Starting Claude Code with GLM-4.6..."',
        'Write-Host "CONFIG: Config directory: $env:CLAUDE_HOME"',
        'Write-Host ""',
        '',
        '# Check if claude exists',
        'if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {',
        '    Write-Host "ERROR: ''claude'' command not found!"',
        '    Write-Host "Please ensure Claude Code is installed and in your PATH"',
        '    exit 1',
        '}',
        '',
        '# Run the actual claude command',
        '& claude $args'
    ) -join "`n"

    Set-Content -Path $wrapperPath -Value $wrapperContent
    Protect-KeyFile -Path $wrapperPath
    Write-Host "OK: Installed claude-glm-4.6 at $wrapperPath" -ForegroundColor Green
}

# Create the GLM-5.3 wrapper (1M context)
function New-ClaudeGlm53Wrapper {
    $wrapperPath = Join-Path $UserBinDir "claude-glm-5.3.ps1"

    $wrapperContent = @(
        '# Claude-GLM-5.3 - Claude Code with Z.AI GLM-5.3 (1M context)',
        '',
        '# Set Z.AI environment variables',
        '$env:ANTHROPIC_BASE_URL = "https://api.z.ai/api/anthropic"',
        "`$env:ANTHROPIC_AUTH_TOKEN = `"$ZaiApiKey`"",
        '$env:ANTHROPIC_DEFAULT_OPUS_MODEL = "glm-5.3[1m]"',
        '$env:ANTHROPIC_DEFAULT_SONNET_MODEL = "glm-5.3[1m]"',
        '$env:ANTHROPIC_DEFAULT_HAIKU_MODEL = "glm-4.7"',
        '$env:CLAUDE_CODE_AUTO_COMPACT_WINDOW = "900000"',
        '',
        '# Use custom config directory to avoid conflicts',
        "`$env:CLAUDE_HOME = `"$Glm53ConfigDir`"",
        '',
        '# Create config directory if it doesn''t exist',
        'if (-not (Test-Path $env:CLAUDE_HOME)) {',
        '    New-Item -ItemType Directory -Path $env:CLAUDE_HOME -Force | Out-Null',
        '}',
        '',
        '# Create/update settings file with GLM configuration',
        '$settingsJson = "{`"env`":{`"ANTHROPIC_BASE_URL`":`"https://api.z.ai/api/anthropic`",`"ANTHROPIC_AUTH_TOKEN`":`"' + $ZaiApiKey + '`",`"ANTHROPIC_DEFAULT_OPUS_MODEL`":`"glm-5.3[1m]`",`"ANTHROPIC_DEFAULT_SONNET_MODEL`":`"glm-5.3[1m]`",`"ANTHROPIC_DEFAULT_HAIKU_MODEL`":`"glm-4.7`",`"CLAUDE_CODE_AUTO_COMPACT_WINDOW`":`"900000`"}}"',
        $WrapperSettingsWriteBlock,
        '',
        '# Launch Claude Code with custom config',
        'Write-Host "LAUNCH: Starting Claude Code with GLM-5.3 (1M context)..."',
        'Write-Host "CONFIG: Config directory: $env:CLAUDE_HOME"',
        'Write-Host ""',
        '',
        '# Check if claude exists',
        'if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {',
        '    Write-Host "ERROR: ''claude'' command not found!"',
        '    Write-Host "Please ensure Claude Code is installed and in your PATH"',
        '    exit 1',
        '}',
        '',
        '# Run the actual claude command',
        '& claude $args'
    ) -join "`n"

    Set-Content -Path $wrapperPath -Value $wrapperContent
    Protect-KeyFile -Path $wrapperPath
    Write-Host "OK: Installed claude-glm-5.3 at $wrapperPath" -ForegroundColor Green
}

# Create the GLM-5.4 wrapper (1M context)
function New-ClaudeGlm54Wrapper {
    $wrapperPath = Join-Path $UserBinDir "claude-glm-5.4.ps1"

    $wrapperContent = @(
        '# Claude-GLM-5.4 - Claude Code with Z.AI GLM-5.4 (1M context)',
        '',
        '# Set Z.AI environment variables',
        '$env:ANTHROPIC_BASE_URL = "https://api.z.ai/api/anthropic"',
        "`$env:ANTHROPIC_AUTH_TOKEN = `"$ZaiApiKey`"",
        '$env:ANTHROPIC_DEFAULT_OPUS_MODEL = "glm-5.4[1m]"',
        '$env:ANTHROPIC_DEFAULT_SONNET_MODEL = "glm-5.4[1m]"',
        '$env:ANTHROPIC_DEFAULT_HAIKU_MODEL = "glm-4.7"',
        '$env:CLAUDE_CODE_AUTO_COMPACT_WINDOW = "900000"',
        '',
        '# Use custom config directory to avoid conflicts',
        "`$env:CLAUDE_HOME = `"$Glm54ConfigDir`"",
        '',
        '# Create config directory if it doesn''t exist',
        'if (-not (Test-Path $env:CLAUDE_HOME)) {',
        '    New-Item -ItemType Directory -Path $env:CLAUDE_HOME -Force | Out-Null',
        '}',
        '',
        '# Create/update settings file with GLM configuration',
        '$settingsJson = "{`"env`":{`"ANTHROPIC_BASE_URL`":`"https://api.z.ai/api/anthropic`",`"ANTHROPIC_AUTH_TOKEN`":`"' + $ZaiApiKey + '`",`"ANTHROPIC_DEFAULT_OPUS_MODEL`":`"glm-5.4[1m]`",`"ANTHROPIC_DEFAULT_SONNET_MODEL`":`"glm-5.4[1m]`",`"ANTHROPIC_DEFAULT_HAIKU_MODEL`":`"glm-4.7`",`"CLAUDE_CODE_AUTO_COMPACT_WINDOW`":`"900000`"}}"',
        $WrapperSettingsWriteBlock,
        '',
        '# Launch Claude Code with custom config',
        'Write-Host "LAUNCH: Starting Claude Code with GLM-5.4 (1M context)..."',
        'Write-Host "CONFIG: Config directory: $env:CLAUDE_HOME"',
        'Write-Host ""',
        '',
        '# Check if claude exists',
        'if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {',
        '    Write-Host "ERROR: ''claude'' command not found!"',
        '    Write-Host "Please ensure Claude Code is installed and in your PATH"',
        '    exit 1',
        '}',
        '',
        '# Run the actual claude command',
        '& claude $args'
    ) -join "`n"

    Set-Content -Path $wrapperPath -Value $wrapperContent
    Protect-KeyFile -Path $wrapperPath
    Write-Host "OK: Installed claude-glm-5.4 at $wrapperPath" -ForegroundColor Green
}

# Remove deprecated GLM wrappers and command shims
function Remove-DeprecatedGlmArtifacts {
    # GLM-4.6 was previously deprecated but has since been restored.
    # This function intentionally performs no removal; kept as a hook
    # for any future deprecations.
    $deprecatedWrappers = @()

    foreach ($wrapper in $deprecatedWrappers) {
        if (Test-Path $wrapper) {
            try {
                Remove-Item -Path $wrapper -Force -ErrorAction Stop
                Write-DebugLog "Removed deprecated wrapper: $wrapper"
            } catch {
                Write-DebugLog "Could not remove deprecated wrapper: $wrapper : $_"
            }
        }
    }

    $deprecatedShims = @()
    foreach ($name in $deprecatedShims) {
        $shimPath = Join-Path $CmdShimDir "$name.cmd"
        if (Test-Path $shimPath) {
            try {
                Remove-Item -Path $shimPath -Force -ErrorAction Stop
                Write-DebugLog "Removed deprecated CMD shim: $shimPath"
            } catch {
                Write-DebugLog "Could not remove deprecated CMD shim: $shimPath : $_"
            }
        }
    }
}

# Create .cmd shims so commands also work in cmd/Anaconda
function New-CmdShim {
    param(
        [string]$Name,
        [string]$TargetScript,
        [string]$ExtraArgs = ""
    )

    if (-not (Test-Path $CmdShimDir)) {
        try {
            New-Item -ItemType Directory -Path $CmdShimDir -Force | Out-Null
        } catch {
            Write-Host "WARNING: Could not create CMD shim directory at $CmdShimDir" -ForegroundColor Yellow
            return
        }
    }

    $shimPath = Join-Path $CmdShimDir "$Name.cmd"

    $shimContent = if ([string]::IsNullOrWhiteSpace($ExtraArgs)) {
        "@echo off`r`npowershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$TargetScript`" %*`r`n"
    } else {
        "@echo off`r`npowershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$TargetScript`" $ExtraArgs %*`r`n"
    }

    try {
        Set-Content -Path $shimPath -Value $shimContent -Encoding ascii
        Write-Host "OK: Created CMD shim: $shimPath" -ForegroundColor Green
    } catch {
        Write-Host "WARNING: Failed to create CMD shim for $Name at $shimPath" -ForegroundColor Yellow
    }
}

# Remove wrappers and shims this version no longer ships.
#
# Z.AI retired these model IDs: a request for them is silently served by a
# different model (glm-5 / glm-5.1 / glm-5.2 -> glm-5.3, glm-4.5-air -> glm-4.7),
# so a wrapper named after one no longer does what its name says. Deleting the
# script and its .cmd shim is what makes the retirement real -- the matching
# profile aliases are stripped separately by Add-PowerShellAliases.
#
# Called AFTER the wrappers are (re)created, so Get-ExistingZaiApiKey can still
# recover a key from an old wrapper on an upgrading machine.
#
# Config directories (~\.claude-glm-52 etc.) are deliberately NOT deleted: they
# hold the user's own Claude Code session state, not installer output.
function Remove-RetiredWrappers {
    $retiredScripts = @(
        "claude-glm.ps1",
        "claude-glm-5.1.ps1",
        "claude-glm-5.2.ps1",
        "claude-glm-4.5-air.ps1",
        "claude-glm-fast.ps1"
    )
    $retiredShims = @(
        "ccg5", "ccg5D", "ccg5Dd", "ccg5A",
        "ccg51", "ccg51D", "ccg51Dd", "ccg51A",
        "ccg52", "ccg52D", "ccg52Dd", "ccg52A",
        "ccg45air", "ccg45airD", "ccg45airDd", "ccg45airA",
        "ccf"
    )

    $removed = 0
    foreach ($name in $retiredScripts) {
        $path = Join-Path $UserBinDir $name
        if (Test-Path $path) {
            # A failed removal must not stop the install, and must not pass
            # silently either: the wrapper left behind still carries the user's
            # API key and still points at a name Z.AI no longer serves.
            Remove-Item $path -Force -ErrorAction SilentlyContinue
            if (Test-Path $path) {
                Write-Host "WARNING: Could not remove retired wrapper: $path" -ForegroundColor Yellow
                Write-Host "   Delete it manually - it still holds your API key." -ForegroundColor Yellow
            } else {
                $removed++
            }
        }
    }
    foreach ($name in $retiredShims) {
        $path = Join-Path $CmdShimDir "$name.cmd"
        if (Test-Path $path) {
            Remove-Item $path -Force -ErrorAction SilentlyContinue
            if (Test-Path $path) {
                Write-Host "WARNING: Could not remove retired CMD shim: $path" -ForegroundColor Yellow
                Write-Host "   Delete it manually - it still launches a model name that is no longer served." -ForegroundColor Yellow
            } else {
                $removed++
            }
        }
    }

    if ($removed -gt 0) {
        Write-Host "CLEANUP: Removed $removed retired wrapper/shim file(s) - that model is no longer served under its own name" -ForegroundColor Yellow
    }
}

# Keep MoAI-ADK's GLM key file in step with the key this installer just wrote.
# Mirrors sync_moai_env_glm in install.sh.
#
# MoAI-ADK (the `moai` CLI) does not read the wrappers: it takes its Z.AI
# credential from ~\.moai\.env.glm, under the name GLM_API_KEY. That is a
# different file and a different variable name from the ANTHROPIC_AUTH_TOKEN
# this installer embeds, and nothing ever kept the two in step - so rotating the
# key here left MoAI-ADK authenticating with the previous one until the user
# noticed and hand-edited the file.
#
# Deliberately does NOT create the file. Its absence means MoAI-ADK is not
# installed, or has never been configured; writing a key file for a tool the
# user does not run is not this installer's business.
#
# Never fails the install. A sync that cannot happen is reported and skipped:
# the wrappers are already written by this point, and aborting here would leave
# a correct GLM install looking like a failed one.
function Sync-MoaiEnvGlm {
    $envFile = Join-Path $env:USERPROFILE ".moai\.env.glm"

    if (-not (Test-Path -LiteralPath $envFile -PathType Leaf)) {
        Write-DebugLog "Sync-MoaiEnvGlm: $envFile absent - MoAI-ADK not configured, nothing to sync"
        return
    }

    # Nothing to propagate while the key is still the placeholder (the user
    # declined to enter one). Overwriting a real GLM_API_KEY with the literal
    # YOUR_ZAI_API_KEY_HERE would break a working MoAI-ADK install.
    if ((-not $ZaiApiKey) -or ($ZaiApiKey -eq "YOUR_ZAI_API_KEY_HERE")) {
        Write-DebugLog "Sync-MoaiEnvGlm: no real key in hand - leaving $envFile untouched"
        return
    }

    try {
        # Read as explicit UTF-8, not with Get-Content: Windows PowerShell 5.1
        # decodes a BOM-less file with the ANSI codepage, so a non-ASCII comment
        # came back as mojibake after the round trip. ReadAllLines also consumes a
        # BOM when one is present, so a Notepad-saved file is healed, not carried on.
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        $lines = @([System.IO.File]::ReadAllLines($envFile, $utf8NoBom))

        # Three cases in one pass: replace the first GLM_API_KEY line where it
        # stands (preserving the file's comments and ordering), drop any
        # duplicate GLM_API_KEY lines (a later one would win and re-introduce
        # the stale key), and append the line when the file has none.
        $out = New-Object System.Collections.Generic.List[string]
        $seen = $false
        foreach ($line in $lines) {
            if ($line -match '^\s*GLM_API_KEY\s*=') {
                if (-not $seen) {
                    $out.Add("GLM_API_KEY=$ZaiApiKey")
                    $seen = $true
                }
                continue
            }
            $out.Add($line)
        }
        if (-not $seen) {
            $out.Add("GLM_API_KEY=$ZaiApiKey")
        }

        # Written to a sibling temp file and moved into place, so an
        # interrupted write never leaves a truncated credential file. The temp
        # file is created empty and ACL-hardened BEFORE it holds the key, so the
        # credential never exists on disk under a default ACL.
        #
        # Not Set-Content -Encoding UTF8: under Windows PowerShell 5.1 that
        # writes a BOM, and a BOM on the first line turns `GLM_API_KEY=...` into
        # a key name no dotenv parser recognises. LF line endings for the same
        # reason — a trailing CR would ride along inside the parsed value.
        # UTF8Encoding($false) is BOM-less, and with the explicit UTF-8 read above
        # it preserves any non-ASCII comment the file already carried (-Encoding
        # ascii would mangle it).
        $tmpFile = "$envFile.tmp$PID"
        [System.IO.File]::WriteAllText($tmpFile, "", $utf8NoBom)
        Protect-KeyFile -Path $tmpFile
        [System.IO.File]::WriteAllText($tmpFile, (($out -join "`n") + "`n"), $utf8NoBom)
        Move-Item -LiteralPath $tmpFile -Destination $envFile -Force -ErrorAction Stop
        Protect-KeyFile -Path $envFile

        Write-Host "OK: Synced GLM_API_KEY in $envFile (MoAI-ADK)" -ForegroundColor Green
    } catch {
        if ($tmpFile -and (Test-Path -LiteralPath $tmpFile)) {
            Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue
        }
        Write-Host "WARNING: Could not update $envFile - MoAI-ADK's GLM_API_KEY is unchanged." -ForegroundColor Yellow
        Write-Host "         Set it by hand to the same key you just entered." -ForegroundColor Yellow
    }
}

function Add-CmdShims {
    Remove-DeprecatedGlmArtifacts
    Remove-DangerSkipArtifacts
    # Ensure the main wrappers exist before creating shims
    New-CmdShim -Name "ccg"      -TargetScript (Join-Path $UserBinDir "claude-glm-5.4.ps1")
    New-CmdShim -Name "ccg5t"    -TargetScript (Join-Path $UserBinDir "claude-glm-5-turbo.ps1")
    New-CmdShim -Name "ccg53"    -TargetScript (Join-Path $UserBinDir "claude-glm-5.3.ps1")
    New-CmdShim -Name "ccg54"    -TargetScript (Join-Path $UserBinDir "claude-glm-5.4.ps1")
    New-CmdShim -Name "ccg47"    -TargetScript (Join-Path $UserBinDir "claude-glm-4.7.ps1")
    New-CmdShim -Name "ccg46"    -TargetScript (Join-Path $UserBinDir "claude-glm-4.6.ps1")
    New-CmdShim -Name "ccg45"    -TargetScript (Join-Path $UserBinDir "claude-glm-4.5.ps1")
    New-CmdShim -Name "ccg45v"   -TargetScript (Join-Path $UserBinDir "claude-glm-4.5v.ps1")

    New-CmdShim -Name "ccgD"       -TargetScript (Join-Path $UserBinDir "claude-glm-5.4.ps1")      -ExtraArgs "--dangerously-skip-permissions"
    New-CmdShim -Name "ccgDd"      -TargetScript (Join-Path $UserBinDir "claude-glm-5.4.ps1")      -ExtraArgs "--dangerously-skip-permissions -d"
    New-CmdShim -Name "ccg5tD"     -TargetScript (Join-Path $UserBinDir "claude-glm-5-turbo.ps1")  -ExtraArgs "--dangerously-skip-permissions"
    New-CmdShim -Name "ccg5tDd"    -TargetScript (Join-Path $UserBinDir "claude-glm-5-turbo.ps1")  -ExtraArgs "--dangerously-skip-permissions -d"
    New-CmdShim -Name "ccg53D"     -TargetScript (Join-Path $UserBinDir "claude-glm-5.3.ps1")      -ExtraArgs "--dangerously-skip-permissions"
    New-CmdShim -Name "ccg53Dd"    -TargetScript (Join-Path $UserBinDir "claude-glm-5.3.ps1")      -ExtraArgs "--dangerously-skip-permissions -d"
    New-CmdShim -Name "ccg54D"     -TargetScript (Join-Path $UserBinDir "claude-glm-5.4.ps1")      -ExtraArgs "--dangerously-skip-permissions"
    New-CmdShim -Name "ccg54Dd"    -TargetScript (Join-Path $UserBinDir "claude-glm-5.4.ps1")      -ExtraArgs "--dangerously-skip-permissions -d"
    New-CmdShim -Name "ccg47D"     -TargetScript (Join-Path $UserBinDir "claude-glm-4.7.ps1")      -ExtraArgs "--dangerously-skip-permissions"
    New-CmdShim -Name "ccg47Dd"    -TargetScript (Join-Path $UserBinDir "claude-glm-4.7.ps1")      -ExtraArgs "--dangerously-skip-permissions -d"
    New-CmdShim -Name "ccg46D"     -TargetScript (Join-Path $UserBinDir "claude-glm-4.6.ps1")      -ExtraArgs "--dangerously-skip-permissions"
    New-CmdShim -Name "ccg46Dd"    -TargetScript (Join-Path $UserBinDir "claude-glm-4.6.ps1")      -ExtraArgs "--dangerously-skip-permissions -d"
    New-CmdShim -Name "ccg45D"     -TargetScript (Join-Path $UserBinDir "claude-glm-4.5.ps1")      -ExtraArgs "--dangerously-skip-permissions"
    New-CmdShim -Name "ccg45Dd"    -TargetScript (Join-Path $UserBinDir "claude-glm-4.5.ps1")      -ExtraArgs "--dangerously-skip-permissions -d"
    New-CmdShim -Name "ccg45vD"    -TargetScript (Join-Path $UserBinDir "claude-glm-4.5v.ps1")     -ExtraArgs "--dangerously-skip-permissions"
    New-CmdShim -Name "ccg45vDd"   -TargetScript (Join-Path $UserBinDir "claude-glm-4.5v.ps1")     -ExtraArgs "--dangerously-skip-permissions -d"

    New-CmdShim -Name "ccgA"       -TargetScript (Join-Path $UserBinDir "claude-glm-5.4.ps1")      -ExtraArgs "--permission-mode auto"
    New-CmdShim -Name "ccg45A"     -TargetScript (Join-Path $UserBinDir "claude-glm-4.5.ps1")      -ExtraArgs "--permission-mode auto"
    New-CmdShim -Name "ccg45vA"    -TargetScript (Join-Path $UserBinDir "claude-glm-4.5v.ps1")     -ExtraArgs "--permission-mode auto"
    New-CmdShim -Name "ccg46A"     -TargetScript (Join-Path $UserBinDir "claude-glm-4.6.ps1")      -ExtraArgs "--permission-mode auto"
    New-CmdShim -Name "ccg47A"     -TargetScript (Join-Path $UserBinDir "claude-glm-4.7.ps1")      -ExtraArgs "--permission-mode auto"
    New-CmdShim -Name "ccg5tA"     -TargetScript (Join-Path $UserBinDir "claude-glm-5-turbo.ps1")  -ExtraArgs "--permission-mode auto"
    New-CmdShim -Name "ccg53A"     -TargetScript (Join-Path $UserBinDir "claude-glm-5.3.ps1")      -ExtraArgs "--permission-mode auto"
    New-CmdShim -Name "ccg54A"     -TargetScript (Join-Path $UserBinDir "claude-glm-5.4.ps1")      -ExtraArgs "--permission-mode auto"
}

# Check Claude Code availability
function Test-ClaudeInstallation {
    Write-Host "CHECKING: Claude Code installation..."

    if (Get-Command claude -ErrorAction SilentlyContinue) {
        $claudePath = (Get-Command claude).Source
        Write-Host "OK: Claude Code found at: $claudePath"
        return $true
    } else {
        Write-Host "WARNING: Claude Code not found in PATH"
        Write-Host ""
        Write-Host "Options:"
        Write-Host "1. If Claude Code is installed elsewhere, add it to PATH first"
        Write-Host "2. Install Claude Code from: https://www.anthropic.com/claude-code"
        Write-Host "3. Continue anyway (wrappers will be created but will not work until claude is available)"
        Write-Host ""
        $continue = Read-Host "Continue with installation? (y/n)"
        if ($continue -ne "y" -and $continue -ne "Y") {
            Write-Host "Installation cancelled."
            exit 1
        }
        return $false
    }
}

# Report installation errors to GitHub
function Report-Error {
    param(
        [string]$ErrorMessage,
        [string]$ErrorLine = "",
        [object]$ErrorRecord = $null
    )

    Write-Host ""
    Write-Host "=============================================" -ForegroundColor Red
    Write-Host "ERROR: Installation failed!" -ForegroundColor Red
    Write-Host "=============================================" -ForegroundColor Red
    Write-Host ""

    # Collect system information
    $osInfo = try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
        "Windows $($os.Version) ($($os.Caption))"
    } catch {
        "Windows (version unknown)"
    }

    $psVersion = $PSVersionTable.PSVersion.ToString()
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss UTC"

    # Sanitize error message (remove API keys)
    $sanitizedError = $ErrorMessage -replace 'ANTHROPIC_AUTH_TOKEN\s*=\s*\S+', 'ANTHROPIC_AUTH_TOKEN="[REDACTED]"'
    $sanitizedError = $sanitizedError -replace 'ZaiApiKey\s*=\s*\S+', 'ZaiApiKey="[REDACTED]"'
    $sanitizedError = $sanitizedError -replace '\$ZaiApiKey\s*=\s*"\S+"', '$ZaiApiKey="[REDACTED]"'

    # Display error details to user
    Write-Host "Error Details:" -ForegroundColor Yellow
    Write-Host $sanitizedError -ForegroundColor White
    if ($ErrorLine) {
        Write-Host "Location: $ErrorLine" -ForegroundColor Gray
    }
    Write-Host ""

    # Ask if user wants to report the error
    Write-Host "Would you like to report this error to GitHub?" -ForegroundColor Cyan
    Write-Host "This will open your browser with a pre-filled issue report." -ForegroundColor Gray
    $reportChoice = Read-Host "Report error? (y/n)"
    Write-Host ""

    if ($reportChoice -ne "y" -and $reportChoice -ne "Y") {
        Write-Host "Error not reported. You can get help at:" -ForegroundColor Yellow
        Write-Host "  https://github.com/windysky/claude-glm-wrapper/issues" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Press Enter to close..." -ForegroundColor Gray
        $null = Read-Host
        return
    }

    # Get additional context
    $claudeFound = if (Get-Command claude -ErrorAction SilentlyContinue) { "Yes" } else { "No" }

    # Build error report (using string concatenation to avoid here-string parsing issues)
    $issueBody = "## Installation Error (Windows PowerShell)`n`n"
    $issueBody += "**OS:** $osInfo`n"
    $issueBody += "**PowerShell:** $psVersion`n"
    $issueBody += "**Timestamp:** $timestamp`n`n"
    $issueBody += "### Error Details:`n"
    $issueBody += "``````n"
    $issueBody += "$sanitizedError`n"
    $issueBody += "``````n`n"

    if ($ErrorLine) {
        $issueBody += "**Error Location:** $ErrorLine`n`n"
    }

    $issueBody += "### System Information:`n"
    $issueBody += "- Installation Location: $UserBinDir`n"
    $issueBody += "- Claude Code Found: $claudeFound`n"

    try {
        $execPolicy = Get-ExecutionPolicy -Scope CurrentUser -ErrorAction SilentlyContinue
        $issueBody += "- PowerShell Execution Policy: $execPolicy`n"
    } catch {
        $issueBody += "- PowerShell Execution Policy: Unknown`n"
    }

    $issueBody += "`n### Additional Context:`n"

    if ($ErrorRecord) {
        try {
            $exceptionType = $ErrorRecord.Exception.GetType().FullName
            $category = $ErrorRecord.CategoryInfo.Category
            $issueBody += "- Exception Type: $exceptionType`n"
            $issueBody += "- Category: $category`n"
        } catch {
            $issueBody += "- Additional error details unavailable`n"
        }
    }

    $issueBody += "`n---`n"
    $issueBody += "*This error was automatically reported by the installer. Please add any additional context below.*"

    # URL encode the body (native PowerShell method, no dependencies)
    Write-DebugLog "Encoding error report for URL..."

    # Truncate body if too long (GitHub has URL limits)
    if ($issueBody.Length -gt 5000) {
        $issueBody = $issueBody.Substring(0, 5000) + "`n`n[Report truncated due to length]"
        Write-DebugLog "Truncated error report to 5000 characters"
    }

    # Use native PowerShell URL encoding
    $encodedBody = [uri]::EscapeDataString($issueBody)
    $encodedTitle = [uri]::EscapeDataString("Installation Error: Windows PowerShell")

    $issueUrl = "https://github.com/windysky/claude-glm-wrapper/issues/new?title=$encodedTitle`&body=$encodedBody`&labels=bug,windows,installation"

    Write-Host "INFO: Error details have been prepared for reporting."
    Write-Host ""

    # Try multiple methods to open the browser
    $browserOpened = $false

    Write-DebugLog "Attempting to open browser with Start-Process..."
    try {
        Start-Process $issueUrl -ErrorAction Stop
        $browserOpened = $true
        Write-Host "OK: Browser opened with pre-filled error report." -ForegroundColor Green
    } catch {
        Write-DebugLog "Start-Process failed: $_"
    }

    if (-not $browserOpened) {
        Write-DebugLog "Attempting to open browser with cmd /c start..."
        try {
            & cmd /c start $issueUrl 2>$null
            if ($LASTEXITCODE -eq 0) {
                $browserOpened = $true
                Write-Host "OK: Browser opened with pre-filled error report." -ForegroundColor Green
            }
        } catch {
            Write-DebugLog "cmd /c start failed: $_"
        }
    }

    if (-not $browserOpened) {
        Write-DebugLog "Attempting to open browser with explorer.exe..."
        try {
            & explorer.exe $issueUrl
            $browserOpened = $true
            Write-Host "OK: Browser opened with pre-filled error report." -ForegroundColor Green
        } catch {
            Write-DebugLog "explorer.exe failed: $_"
        }
    }

    if (-not $browserOpened) {
        Write-Host "WARNING: Could not open browser automatically." -ForegroundColor Yellow
        Write-Host ""
        Write-Host "Please copy and open this URL manually:" -ForegroundColor Yellow
        Write-Host $issueUrl -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Or press Enter to see a shortened URL..." -ForegroundColor Gray
        $null = Read-Host

        # Create a shorter URL with just the title
        $shortUrl = "https://github.com/windysky/claude-glm-wrapper/issues/new?title=$encodedTitle`&labels=bug,windows,installation"
        Write-Host "Shortened URL (add error details manually):" -ForegroundColor Yellow
        Write-Host $shortUrl -ForegroundColor Cyan
    }

    Write-Host ""

    # Add instructions and wait for user
    if ($browserOpened) {
        Write-Host "Please review the error report in your browser and submit the issue." -ForegroundColor Cyan
        Write-Host "After submitting (or if you choose not to), return here." -ForegroundColor Gray
    }

    Write-Host ""
    Write-Host "Press Enter to continue..." -ForegroundColor Gray
    $null = Read-Host
}

# Main installation
function Install-ClaudeGlm {
    Write-Host "INSTALLER: Claude-GLM PowerShell Installer for Windows"
    Write-Host "==============================================="
    Write-Host ""
    Write-Host "This installer:"
    Write-Host "  * Does NOT require administrator rights"
    Write-Host "  * Installs to: $UserBinDir"
    Write-Host "  * Works on Windows systems"
    Write-Host ""

    if ($Debug) {
        Write-Host "DEBUG: Debug mode enabled" -ForegroundColor Gray
        Write-Host ""
    }

    Write-DebugLog "Starting installation process..."

    # Check Claude Code
    Write-DebugLog "Checking Claude Code installation..."
    $null = Test-ClaudeInstallation

    # Setup user bin directory
    Write-DebugLog "Setting up user bin directory..."
    Setup-UserBin
    Test-UserBinInPath

    # Clean up old installations from different locations
    Write-DebugLog "Checking for old installations..."
    Remove-OldWrappers
    Remove-CcxArtifacts
    Remove-DangerSkipArtifacts

    # Check if already installed
    $glmWrapper = Join-Path $UserBinDir "claude-glm.ps1"
    $glm5tWrapper = Join-Path $UserBinDir "claude-glm-5-turbo.ps1"
    $glm51Wrapper = Join-Path $UserBinDir "claude-glm-5.1.ps1"
    $glm52Wrapper = Join-Path $UserBinDir "claude-glm-5.2.ps1"
    $glm53Wrapper = Join-Path $UserBinDir "claude-glm-5.3.ps1"
    $glm54Wrapper = Join-Path $UserBinDir "claude-glm-5.4.ps1"
    $glm47Wrapper = Join-Path $UserBinDir "claude-glm-4.7.ps1"
    $glm46Wrapper = Join-Path $UserBinDir "claude-glm-4.6.ps1"
    $glm45vWrapper = Join-Path $UserBinDir "claude-glm-4.5v.ps1"
    $glm45airWrapper = Join-Path $UserBinDir "claude-glm-4.5-air.ps1"
    $glm45Wrapper = Join-Path $UserBinDir "claude-glm-4.5.ps1"
    $glmFastWrapper = Join-Path $UserBinDir "claude-glm-fast.ps1"

    if ((Test-Path $glmWrapper) -or (Test-Path $glm5tWrapper) -or (Test-Path $glm51Wrapper) -or (Test-Path $glm52Wrapper) -or (Test-Path $glm53Wrapper) -or (Test-Path $glm54Wrapper) -or (Test-Path $glm47Wrapper) -or (Test-Path $glm46Wrapper) -or (Test-Path $glm45vWrapper) -or (Test-Path $glm45airWrapper) -or (Test-Path $glm45Wrapper) -or (Test-Path $glmFastWrapper)) {
        Write-Host ""
        Write-Host "OK: Existing installation detected!"
        Write-Host "1. Update API key only"
        Write-Host "2. Reset wrappers/aliases using existing API key"
        Write-Host "3. Reinstall everything"
        Write-Host "4. Cancel"
        $choice = Read-Host "Choice (1-4)"

        switch ($choice) {
            "1" {
                $inputKey = Read-Host "Enter your Z.AI API key"
                if ($inputKey) {
                    if (-not (Test-ZaiApiKey $inputKey)) {
                        exit 1
                    }
                    $script:ZaiApiKey = $inputKey
                    New-ClaudeGlm5tWrapper
                    New-ClaudeGlm53Wrapper
                    New-ClaudeGlm54Wrapper
                    New-ClaudeGlm47Wrapper
                    New-ClaudeGlm46Wrapper
                    New-ClaudeGlm45vWrapper
                    New-ClaudeGlm45Wrapper
                    Remove-RetiredWrappers
                    Add-PowerShellAliases
                    Add-CmdShims
                    Sync-MoaiEnvGlm
                    Write-Host "OK: API key updated!"
                    Write-Host ""
                    Write-Host "IMPORTANT: this PowerShell session still has the OLD profile loaded."
                    Write-Host "           Aliases were rewritten on disk, but a running session reads"
                    Write-Host "           the profile only once, at startup. Reload before using them:"
                    Write-Host ""
                    Write-Host "   . `$PROFILE            # or just open a new PowerShell window"
                    Write-Host ""
                    exit 0
                }
            }
            "2" {
                $existingKey = Get-ExistingZaiApiKey
                if (-not $existingKey) {
                    $inputKey = Read-Host "Enter your Z.AI API key"
                    if (-not $inputKey) {
                        exit 0
                    }
                    $existingKey = $inputKey
                }

                # Also covers a key recovered from an on-disk wrapper: a wrapper
                # poisoned by an earlier install must not be re-injected here.
                if (-not (Test-ZaiApiKey $existingKey)) {
                    Write-Host "   If this key came from an existing wrapper, choose" -ForegroundColor Yellow
                    Write-Host "   option 1 (Update API key only) and enter a clean key." -ForegroundColor Yellow
                    exit 1
                }

                $script:ZaiApiKey = $existingKey
                New-ClaudeGlm5tWrapper
                New-ClaudeGlm53Wrapper
                New-ClaudeGlm54Wrapper
                New-ClaudeGlm47Wrapper
                New-ClaudeGlm46Wrapper
                New-ClaudeGlm45vWrapper
                New-ClaudeGlm45Wrapper
                Remove-RetiredWrappers
                Add-PowerShellAliases
                Add-CmdShims
                Sync-MoaiEnvGlm
                Write-Host "OK: Reset complete!"
                Write-Host ""
                Write-Host "IMPORTANT: this PowerShell session still has the OLD profile loaded."
                Write-Host "           Aliases were rewritten on disk, but a running session reads"
                Write-Host "           the profile only once, at startup. Reload before using them:"
                Write-Host ""
                Write-Host "   . `$PROFILE            # or just open a new PowerShell window"
                Write-Host ""
                exit 0
            }
            "3" {
                Write-Host "Reinstalling..."
            }
            default {
                exit 0
            }
        }
    }

    # Get API key
    Write-Host ""
    Write-Host "Enter your Z.AI API key (from https://z.ai/manage-apikey/apikey-list)"
    $inputKey = Read-Host "API Key"

    if ($inputKey) {
        if (-not (Test-ZaiApiKey $inputKey)) {
            exit 1
        }
        $script:ZaiApiKey = $inputKey
        $keyLength = $inputKey.Length
        Write-Host "OK: API key received ($keyLength characters)"
    } else {
        Write-Host "WARNING: No API key provided. Add it manually later to:"
        Write-Host "   $UserBinDir\claude-glm-5-turbo.ps1"
        Write-Host "   $UserBinDir\claude-glm-5.3.ps1"
        Write-Host "   $UserBinDir\claude-glm-5.4.ps1"
        Write-Host "   $UserBinDir\claude-glm-4.5.ps1"
        Write-Host "   $UserBinDir\claude-glm-4.5v.ps1"
        Write-Host "   $UserBinDir\claude-glm-4.6.ps1"
        Write-Host "   $UserBinDir\claude-glm-4.7.ps1"
    }

    # Create wrappers
    New-ClaudeGlm5tWrapper
    New-ClaudeGlm53Wrapper
    New-ClaudeGlm54Wrapper
    New-ClaudeGlm47Wrapper
    New-ClaudeGlm46Wrapper
    New-ClaudeGlm45vWrapper
    New-ClaudeGlm45Wrapper
    Remove-RetiredWrappers
    Add-PowerShellAliases
    Add-CmdShims
    Sync-MoaiEnvGlm

    # Final instructions
    Write-Host ""
    Write-Host "OK: Installation complete!"
    Write-Host ""
    Write-Host "=========================================="
    Write-Host "IMPORTANT: Restart PowerShell or reload profile:"
    Write-Host "=========================================="
    Write-Host ""
    Write-Host "   . `$PROFILE"
    Write-Host ""
    Write-Host "=========================================="
    Write-Host ""
    Write-Host "INFO: After reloading, you can use:"
    Write-Host ""
    Write-Host "Commands:"
    Write-Host "   claude-glm-5-turbo - GLM-5-Turbo"
    Write-Host "   claude-glm-5.3     - GLM-5.3 (1M context)"
    Write-Host "   claude-glm-5.4     - GLM-5.4 (default, 1M context)"
    Write-Host "   claude-glm-4.7     - GLM-4.7"
    Write-Host "   claude-glm-4.6     - GLM-4.6"
    Write-Host "   claude-glm-4.5     - GLM-4.5"
    Write-Host "   claude-glm-4.5v    - GLM-4.5V (vision)"
    Write-Host ""
    Write-Host "Aliases (GLM only -- your 'claude' command is left untouched):"
    Write-Host "   ccg      - claude-glm-5.4 (GLM-5.4, default, 1M context)"
    Write-Host "   ccgD     - ccg --dangerously-skip-permissions"
    Write-Host "   ccgDd    - ccg --dangerously-skip-permissions -d"
    Write-Host "   ccgA     - ccg --permission-mode auto"
    Write-Host "   ccg45    - claude-glm-4.5 (GLM-4.5)"
    Write-Host "   ccg45v   - claude-glm-4.5v (GLM-4.5V, vision)"
    Write-Host "   ccg46    - claude-glm-4.6 (GLM-4.6)"
    Write-Host "   ccg47    - claude-glm-4.7 (GLM-4.7)"
    Write-Host "   ccg5t    - claude-glm-5-turbo (GLM-5-Turbo)"
    Write-Host "   ccg53    - claude-glm-5.3 (GLM-5.3, 1M context)"
    Write-Host "   ccg54    - claude-glm-5.4 (GLM-5.4, same as ccg)"
    Write-Host ""

    if ($ZaiApiKey -eq "YOUR_ZAI_API_KEY_HERE") {
        Write-Host "WARNING: Do not forget to add your API key to:"
        Write-Host "   $UserBinDir\claude-glm-5-turbo.ps1"
        Write-Host "   $UserBinDir\claude-glm-5.3.ps1"
        Write-Host "   $UserBinDir\claude-glm-5.4.ps1"
        Write-Host "   $UserBinDir\claude-glm-4.5.ps1"
        Write-Host "   $UserBinDir\claude-glm-4.5v.ps1"
        Write-Host "   $UserBinDir\claude-glm-4.6.ps1"
        Write-Host "   $UserBinDir\claude-glm-4.7.ps1"
    }

    Write-Host ""
    Write-Host "LOCATION: Installation location: $UserBinDir"
    Write-Host "LOCATION: Config directories: $Glm45ConfigDir, $Glm45vConfigDir, $Glm46ConfigDir, $Glm47ConfigDir, $Glm5tConfigDir, $Glm53ConfigDir, $Glm54ConfigDir"
}

# Test error functionality if requested
if ($TestError) {
    Write-Host "TEST: Testing error reporting functionality..." -ForegroundColor Magenta
    Write-Host ""

    # Show how script was invoked
    if ($env:CLAUDE_GLM_TEST_ERROR) {
        Write-Host "   (Invoked via environment variable)" -ForegroundColor Gray
    }
    Write-Host ""

    # Create a test error
    $testErrorMessage = "This is a test error to verify error reporting works correctly"
    $testErrorLine = "Test mode - no actual error"

    # Create a mock error record
    try {
        throw $testErrorMessage
    } catch {
        Report-Error -ErrorMessage $testErrorMessage -ErrorLine $testErrorLine -ErrorRecord $_
    }

    Write-Host "OK: Test complete. If a browser window opened, error reporting is working!" -ForegroundColor Green
    Write-Host ""
    Write-Host "To run normal installation, use:" -ForegroundColor Gray
    Write-Host "   iwr -useb https://raw.githubusercontent.com/windysky/claude-glm-wrapper/main/install.ps1 | iex" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Press Enter to finish (window will remain open)..." -ForegroundColor Gray
    $null = Read-Host
    # Script will not continue to installation - test mode ends here
}

# Only run installation if not in test mode
if (-not $TestError) {
    # Run installation with error handling
    try {
        $ErrorActionPreference = "Stop"
        Write-DebugLog "Starting installation with ErrorActionPreference = Stop"
        Install-ClaudeGlm
    } catch {
    $errorMessage = $_.Exception.Message
    $errorLine = if ($_.InvocationInfo.ScriptLineNumber) {
        $lineNum = $_.InvocationInfo.ScriptLineNumber
        $scriptName = $_.InvocationInfo.ScriptName
        "Line $lineNum in $scriptName"
    } else {
        "Unknown location"
    }

    Write-DebugLog "Caught error: $errorMessage at $errorLine"
    Report-Error -ErrorMessage $errorMessage -ErrorLine $errorLine -ErrorRecord $_

    # Give user time to read any final messages before stopping
    Write-Host ""
    Write-Host "Installation terminated due to error." -ForegroundColor Red
    Write-Host "Press Enter to finish (window will remain open)..." -ForegroundColor Gray
    $null = Read-Host
    # Return to stop script execution without closing window
    return
    }
}
