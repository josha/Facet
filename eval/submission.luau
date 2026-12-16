--!strict

local Core = require("@verify/src/core")
local Lute = require("@verify/src/lute")
local Evidence = require("@verify/src/evidence")
local Files = require("../tools/facet/lib/files")
local Hash = require("../tools/facet/lib/hash")
local Json = require("../tools/facet/lib/json")
local PowerShell = require("@verify/src/lute/powershell")
local Run = require("../tools/facet/lib/run")
local system = require("@std/system")

local SAVE = [[
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class SealWindow {
	public delegate bool EnumProc(IntPtr h, IntPtr l);
	[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
	[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
	[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr window, StringBuilder sb, int max);
	[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
	[DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr window);
	[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
	[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr window, out uint pid);
	[DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
	[DllImport("user32.dll")] public static extern bool AttachThreadInput(uint attach, uint attachTo, bool flag);
	[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr window);
	[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr window, int command);
	[DllImport("user32.dll")] public static extern void SwitchToThisWindow(IntPtr window, bool altTab);
	[DllImport("user32.dll")] public static extern bool AllowSetForegroundWindow(int processId);
	[DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr l);
	[DllImport("user32.dll")] public static extern bool PostMessage(IntPtr window, uint msg, IntPtr wParam, IntPtr lParam);
	[DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr window, out RECT rect);
	[DllImport("user32.dll")] public static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
	[StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
}
'@
$place = '%s'
$placeLeaf = [System.IO.Path]::GetFileName($place)
$placeStem = [System.IO.Path]::GetFileNameWithoutExtension($place)
$targetPid = [uint32]%d
$studio = Get-Process -Id $targetPid -ErrorAction SilentlyContinue
$script:window = [IntPtr]::Zero
$script:fallbackWindow = [IntPtr]::Zero
$script:titleWindow = [IntPtr]::Zero
$script:titlePid = [uint32]0
[void][SealWindow]::EnumWindows({
	param($h, $l)
	if (-not [SealWindow]::IsWindowVisible($h)) { return $true }
	$p = [uint32]0
	[void][SealWindow]::GetWindowThreadProcessId($h, [ref]$p)
	$sb = New-Object System.Text.StringBuilder 512
	[void][SealWindow]::GetWindowText($h, $sb, 512)
	$title = $sb.ToString()
	if ($p -eq $targetPid) {
		if ($title -like "*$placeLeaf*" -or $title -like "*$placeStem*") {
			$script:window = $h
			return $false
		}
		if ($title -like '*Roblox Studio*' -and $script:fallbackWindow -eq [IntPtr]::Zero) {
			$script:fallbackWindow = $h
		}
	} elseif (($title -like "*$placeLeaf*" -or $title -like "*$placeStem*") -and $script:titleWindow -eq [IntPtr]::Zero) {
		$proc = Get-Process -Id $p -ErrorAction SilentlyContinue
		if ($proc -ne $null -and $proc.ProcessName -like 'RobloxStudio*') {
			$script:titleWindow = $h
			$script:titlePid = $p
		}
	}
	return $true
}, [IntPtr]::Zero)
if ($script:window -ne [IntPtr]::Zero) {
	$window = $script:window
} elseif ($script:titleWindow -ne [IntPtr]::Zero) {
	$window = $script:titleWindow
	$targetPid = $script:titlePid
} elseif ($script:fallbackWindow -ne [IntPtr]::Zero) {
	$window = $script:fallbackWindow
} elseif ($studio -ne $null) {
	$window = $studio.MainWindowHandle
} else {
	$window = [IntPtr]::Zero
}
if ($window -eq [IntPtr]::Zero) { throw "the kept Studio (PID $targetPid) has no matching window for $placeLeaf" }
$before = (Get-Item -LiteralPath $place).LastWriteTimeUtc
function Invoke-UiSave([IntPtr]$target, [int]$procId) {
	try {
		$root = [System.Windows.Automation.AutomationElement]::FromHandle($target)
		if ($root -eq $null) { return $false }
		$fileCond = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'File')
		$fileMenu = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $fileCond)
		if ($fileMenu -eq $null) { return $false }
		$opened = $false
		try {
			$exp = $fileMenu.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern)
			$exp.Expand()
			$opened = $true
		} catch {
			try {
				$invFile = $fileMenu.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
				$invFile.Invoke()
				$opened = $true
			} catch { }
		}
		if (-not $opened) { return $false }
		Start-Sleep -Milliseconds 400
		$desktop = [System.Windows.Automation.AutomationElement]::RootElement
		$pidCond = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ProcessIdProperty, $procId)
		$wins = $desktop.FindAll([System.Windows.Automation.TreeScope]::Children, $pidCond)
		for ($w = 0; $w -lt $wins.Count; $w++) {
			$all = $wins.Item($w).FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
			for ($i = 0; $i -lt $all.Count; $i++) {
				$el = $all.Item($i)
				$n = $el.Current.Name
				if (($n -eq 'Save to File' -or $n -eq 'Save' -or $n -like 'Save to File*') -and $el.Current.IsEnabled) {
					$inv = $el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
					$inv.Invoke()
					return $true
				}
			}
		}
	} catch { }
	return $false
}
function Test-StudioFocused([IntPtr]$target, [uint32]$procId) {
	$fg = [SealWindow]::GetForegroundWindow()
	if ($fg -eq [IntPtr]::Zero) { return $false }
	if ($fg -eq $target) { return $true }
	$fgPid = [uint32]0
	[void][SealWindow]::GetWindowThreadProcessId($fg, [ref]$fgPid)
	return $fgPid -eq $procId
}
function Focus-Studio([IntPtr]$target) {
	$fg = [SealWindow]::GetForegroundWindow()
	$dummy = [uint32]0
	$fgThread = if ($fg -ne [IntPtr]::Zero) { [SealWindow]::GetWindowThreadProcessId($fg, [ref]$dummy) } else { [uint32]0 }
	$curThread = [SealWindow]::GetCurrentThreadId()
	$targetThread = [SealWindow]::GetWindowThreadProcessId($target, [ref]$dummy)
	$attachedFg = $false
	$attachedTarget = $false
	try {
		[void][SealWindow]::AllowSetForegroundWindow(-1)
		if ($fgThread -ne 0 -and $fgThread -ne $curThread) { $attachedFg = [SealWindow]::AttachThreadInput($curThread, $fgThread, $true) }
		if ($targetThread -ne 0 -and $targetThread -ne $curThread) { $attachedTarget = [SealWindow]::AttachThreadInput($curThread, $targetThread, $true) }
		if ([SealWindow]::IsIconic($target)) { [void][SealWindow]::ShowWindow($target, 9) } else { [void][SealWindow]::ShowWindow($target, 5) }
		[SealWindow]::SwitchToThisWindow($target, $true)
		[void][SealWindow]::BringWindowToTop($target)
		[SealWindow]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
		[SealWindow]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
		[void][SealWindow]::SetForegroundWindow($target)
		try {
			$el = [System.Windows.Automation.AutomationElement]::FromHandle($target)
			if ($el -ne $null) { $el.SetFocus() }
		} catch { }
	} finally {
		if ($attachedTarget) { [void][SealWindow]::AttachThreadInput($curThread, $targetThread, $false) }
		if ($attachedFg) { [void][SealWindow]::AttachThreadInput($curThread, $fgThread, $false) }
	}
}
function Invoke-CloseSave([IntPtr]$target, [uint32]$procId) {
	[void][SealWindow]::PostMessage($target, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
	$dlg = [IntPtr]::Zero
	for ($t = 0; $t -lt 35; $t++) {
		Start-Sleep -Milliseconds 150
		$script:foundDlg = [IntPtr]::Zero
		[void][SealWindow]::EnumWindows({
			param($h, $l)
			if ($h -eq $target -or -not [SealWindow]::IsWindowVisible($h)) { return $true }
			$p = [uint32]0
			[void][SealWindow]::GetWindowThreadProcessId($h, [ref]$p)
			if ($p -eq $procId) {
				$sb = New-Object System.Text.StringBuilder 128
				[void][SealWindow]::GetWindowText($h, $sb, 128)
				$title = $sb.ToString()
				if ($title -eq 'RobloxStudio' -or $title -like '*Save*') {
					$rc = New-Object SealWindow+RECT
					[void][SealWindow]::GetClientRect($h, [ref]$rc)
					if ($rc.Right -gt 150 -and $rc.Right -lt 900 -and $rc.Bottom -gt 50 -and $rc.Bottom -lt 400) {
						$script:foundDlg = $h
						return $false
					}
				}
			}
			return $true
		}, [IntPtr]::Zero)
		if ($script:foundDlg -ne [IntPtr]::Zero) { $dlg = $script:foundDlg; break }
	}
	if ($dlg -eq [IntPtr]::Zero) { return $false }
	try {
		$dEl = [System.Windows.Automation.AutomationElement]::FromHandle($dlg)
		if ($dEl -ne $null) {
			$all = $dEl.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
			for ($i = 0; $i -lt $all.Count; $i++) {
				$el = $all.Item($i)
				$n = $el.Current.Name
				if (($n -eq 'Save' -or $n -eq 'Yes' -or $n -eq '&Yes') -and $el.Current.IsEnabled) {
					$el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
					return $true
				}
			}
		}
	} catch { }
	$script:dlgChild = [IntPtr]::Zero
	[void][SealWindow]::EnumChildWindows($dlg, {
		param($ch, $l)
		if ($script:dlgChild -eq [IntPtr]::Zero) { $script:dlgChild = $ch }
		return $true
	}, [IntPtr]::Zero)
	$clickTarget = if ($script:dlgChild -ne [IntPtr]::Zero) { $script:dlgChild } else { $dlg }
	$crc = New-Object SealWindow+RECT
	[void][SealWindow]::GetClientRect($clickTarget, [ref]$crc)
	$cx = [int]($crc.Right * 0.50)
	$cy = [int]($crc.Bottom * 0.80)
	$lp = [IntPtr](($cy -shl 16) -bor ($cx -band 0xFFFF))
	[void][SealWindow]::PostMessage($clickTarget, 0x0200, [IntPtr]0, $lp)
	Start-Sleep -Milliseconds 60
	[void][SealWindow]::PostMessage($clickTarget, 0x0201, [IntPtr]1, $lp)
	Start-Sleep -Milliseconds 60
	[void][SealWindow]::PostMessage($clickTarget, 0x0202, [IntPtr]0, $lp)
	return $true
}
$attempt = 0
while ((Get-Item -LiteralPath $place).LastWriteTimeUtc -le $before) {
	$attempt += 1
	if ($attempt -gt 5) { throw 'Studio did not save the place' }
	$invoked = Invoke-UiSave $window ([int]$targetPid)
	if (-not $invoked) {
		if ([SealWindow]::IsIconic($window)) { [void][SealWindow]::ShowWindow($window, 9) }
		$deadline = (Get-Date).AddSeconds(3)
		while (-not (Test-StudioFocused $window $targetPid) -and (Get-Date) -lt $deadline) {
			Focus-Studio $window
			Start-Sleep -Milliseconds 200
		}
		if (Test-StudioFocused $window $targetPid) {
			[SealWindow]::keybd_event(0x11, 0, 0, [UIntPtr]::Zero)
			[SealWindow]::keybd_event(0x53, 0, 0, [UIntPtr]::Zero)
			[SealWindow]::keybd_event(0x53, 0, 2, [UIntPtr]::Zero)
			[SealWindow]::keybd_event(0x11, 0, 2, [UIntPtr]::Zero)
		} elseif (-not (Invoke-CloseSave $window $targetPid)) {
			$fgNow = [SealWindow]::GetForegroundWindow()
			throw "the kept Studio did not take focus and close-save dialog did not appear (FG=$fgNow, target=$window, pid=$targetPid)"
		}
	}
	$deadline = (Get-Date).AddSeconds(30)
	while (((Get-Item -LiteralPath $place).LastWriteTimeUtc -le $before) -and ((Get-Date) -lt $deadline)) {
		Start-Sleep -Milliseconds 250
	}
}
$size = -1
while ($size -ne (Get-Item -LiteralPath $place).Length) {
	$size = (Get-Item -LiteralPath $place).Length
	Start-Sleep -Seconds 1
}
]]

local SAVE_MACOS = [[
place="$1"
pid="$2"
before=$(stat -f %m "$place") || exit 1
attempt=0
while [ "$(stat -f %m "$place")" -le "$before" ]; do
	attempt=$((attempt + 1))
	if [ "$attempt" -gt 5 ]; then
		echo "Studio did not save the place" >&2
		exit 1
	fi
	osascript \
		-e 'on run argv' \
		-e 'tell application "System Events"' \
		-e 'set kept to first process whose unix id is ((item 1 of argv) as integer)' \
		-e 'set frontmost of kept to true' \
		-e 'delay 0.5' \
		-e 'if not (frontmost of kept) then error "the kept Studio did not take focus"' \
		-e 'keystroke "s" using command down' \
		-e 'end tell' \
		-e 'end run' "$pid" || exit 1
	waited=0
	while [ "$(stat -f %m "$place")" -le "$before" ] && [ "$waited" -lt 120 ]; do
		sleep 0.25
		waited=$((waited + 1))
	done
done
size=-1
while [ "$size" != "$(stat -f %z "$place")" ]; do
	size=$(stat -f %z "$place")
	sleep 1
done
]]

export type Platform = "windows" | "macos" | "other"

local function platform(): Platform
	if system.win32 then
		return "windows"
	end
	return if system.macos then "macos" else "other"
end

local function saveCommand(on: Platform, place: string, pid: number): { string }
	if on == "windows" then
		return PowerShell.command(SAVE:format(string.gsub(string.gsub(place, "/", "\\"), "'", "''"), pid))
	elseif on == "macos" then
		return { "/bin/sh", "-c", SAVE_MACOS, "seal", place, tostring(pid) }
	end
	error(
		"this platform has no way to save the kept Studio place. Save it in Studio, then run facetbench snapshot --place PATH",
		0
	)
end

local function saveViaMcp(evidence: string, studioId: string): boolean
	local session = Lute.studio.attach({
		studioId = studioId,
		directory = evidence .. "/save-mcp",
		callSeconds = 45,
		runSeconds = 60,
		authorize = function(): Lute.StudioAuthorization
			return { ok = true }
		end,
	})
	if session == nil then
		return false
	end
	local ok, response = pcall(session.call, "save_place", Json.encode({ studio_id = studioId }))
	pcall(session.close)
	if not ok or response == nil or not response.ok then
		return false
	end
	local body = response.text or ""
	return string.find(body, '"Saved"', 1, true) ~= nil or string.find(body, '"NotNeeded"', 1, true) ~= nil
end

local function save(evidence: string): string
	local kept = Json.decode(Files.read(evidence .. "/studio-place.json"))
	local place = Files.absolute((assert(Json.stringField(kept, "place"), "the kept Studio has no place")))
	local pid = assert(Json.numberField(kept, "pid"), "the kept Studio has no process")
	local studioId = Json.stringField(kept, "studioId")
	if studioId ~= nil and studioId ~= "" and saveViaMcp(evidence, studioId) then
		return place
	end
	local on = platform()
	local saved = Run.capture(saveCommand(on, place, pid))
	if not saved.ok and on == "macos" then
		error(
			"could not save the kept Studio place: "
				.. saved.stderr
				.. saved.stdout
				.. "\nSystem Events sends the Command-S. Allow the program that runs lute under Privacy & Security, Accessibility, "
				.. "or save the place in the kept Studio and run facetbench snapshot --place PATH. The author's place is not changed by a failed save.",
			0
		)
	end
	assert(saved.ok, "could not save the kept Studio place: " .. saved.stderr .. saved.stdout)
	return place
end

local function read(directory: string): Core.Report
	local envelope = Lute.parse(Files.read(directory .. "/submission.verify.json"))
	return Core.decode(Json.field(envelope, "report"))
end

local function subject(report: Core.Report): Core.ArtifactProvenance
	assert(report.total == 1 and report.passed == 1, "submission capture did not pass")
	local evidence = report.results[1].evidence
	assert(evidence and #evidence.checkpoints == 1, "submission checkpoint is missing")
	local artifact = evidence.checkpoints[1].artifacts[1]
	assert(artifact and artifact.provenance, "submission provenance is missing")
	return artifact.provenance
end

local function validate(place: string?, directory: string): Core.Report
	return Core.runCases({
		{
			id = "submission/unchanged",
			name = "submission/unchanged",
			timeoutSeconds = 120,
			run = function(t: Core.Context)
				local saved = read(directory)
				local provenance = subject(saved)
				local verified = Lute.evidenceStore.validate(saved, {
					runId = provenance.runId,
					build = { digest = provenance.build.digest },
					requireClean = false,
					directory = directory .. "/objects",
					maxAgeSeconds = 30 * 24 * 60 * 60,
					required = {
						{
							caseId = "submission/capture",
							actors = { "author" },
							checkpoints = { "place" },
							devices = { "studio" },
						},
					},
				})
				t:expect(verified.ok):toBeTrueWith(Evidence.explain(verified))
				t:expect(Hash.sha256(Files.read(directory .. "/game.rbxl"))):toBe(provenance.build.digest)
				if place ~= nil then
					t:expect(Hash.sha256(Files.read(place))):toBe(provenance.build.digest)
				end
			end,
		},
	}, { executor = "submission-integrity" }, os.clock)
end

local function capture(place: string, directory: string, runId: string): Core.Report
	place, directory = Files.absolute(place), Files.absolute(directory)
	assert(Files.isFile(place), "save the authored Studio place before capturing it")
	assert(
		string.sub(string.lower(place), 1, #directory + 1) ~= string.lower(directory) .. "/",
		"capture needs the saved original place"
	)
	if Files.exists(directory .. "/submission.verify.json") then
		return validate(place, directory)
	end
	assert(not Files.exists(directory), "an incomplete snapshot already exists; do not replace submitted bytes")
	local bytes = Files.read(place)
	assert(
		string.sub(bytes, 1, 8) == "<roblox!" or string.find(bytes, "<roblox", 1, true) ~= nil,
		"submission is not a Roblox place"
	)
	local digest = Hash.sha256(bytes)
	local report = Core.runCases({
		{
			id = "submission/capture",
			name = "submission/capture",
			run = function(t: Core.Context)
				t:checkpoint("author", "place")
			end,
		},
	}, {
		executor = "submission-place",
		capabilities = { "capture" },
		bind = function(): Core.CaseHost
			return {
				name = "submission-place",
				capabilities = { "capture" },
				environment = {},
				now = os.clock,
				invoke = function(): unknown
					return nil
				end,
				capture = function(): { Core.Artifact }
					return { { name = "game.rbxl", reference = place, mediaType = "application/octet-stream" } }
				end,
			}
		end,
	}, os.clock)
	local sealed = Lute.evidenceStore.seal(report, {
		runId = runId,
		device = "studio",
		directory = directory .. "/objects",
		build = { commit = "unversioned", tree = digest, clean = false, digest = digest },
	})
	assert(#sealed.issues == 0, "Verify could not seal the place: " .. Lute.encode(sealed.issues))
	local evidence = assert(sealed.report.results[1].evidence)
	local store = Lute.evidenceStore.localDirectory(directory .. "/objects")
	local frozen, problem = store.get(evidence.checkpoints[1].artifacts[1].reference)
	assert(frozen, problem or "sealed place is unavailable")
	assert(Hash.sha256(Files.read(place)) == digest, "the place changed while capturing the submission")
	assert(Hash.sha256(frozen) == digest, "the frozen place differs from the submission")
	Files.write(directory .. "/game.rbxl", frozen)
	Lute.gate.writeReport(directory .. "/submission.verify.json", runId, sealed.report)
	return validate(place, directory)
end

local function seal(evidence: string, runId: string): Core.Report
	local directory = evidence .. "/submission"
	if Files.exists(directory .. "/submission.verify.json") then
		return validate(nil, directory)
	end
	return capture(save(evidence), directory, runId)
end

return { capture = capture, validate = validate, seal = seal, saveCommand = saveCommand, platform = platform }
