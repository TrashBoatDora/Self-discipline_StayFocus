Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$configPath = "$PSScriptRoot\..\config\settings.json"
$config = Get-Content $configPath -Raw | ConvertFrom-Json

$form = New-Object System.Windows.Forms.Form
$form.Text = "Self-Discipline Settings"
$form.Size = New-Object System.Drawing.Size(900, 550)
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
$form.MaximizeBox = $false
$form.FormBorderStyle = "FixedSingle"

$tabControl = New-Object System.Windows.Forms.TabControl
$tabControl.Size = New-Object System.Drawing.Size(870, 420)
$tabControl.Location = New-Object System.Drawing.Point(10, 10)

# Programs Tab
$tabPrograms = New-Object System.Windows.Forms.TabPage
$tabPrograms.Text = "Programs"
$lblPrograms = New-Object System.Windows.Forms.Label
$lblPrograms.Text = "Blocked Programs (exe):"
$lblPrograms.Location = New-Object System.Drawing.Point(10, 10)
$lblPrograms.Size = New-Object System.Drawing.Size(300, 25)
$lblPrograms.AutoSize = $false
$tabPrograms.Controls.Add($lblPrograms)
$listPrograms = New-Object System.Windows.Forms.CheckedListBox
$listPrograms.Size = New-Object System.Drawing.Size(350, 180)
$listPrograms.Location = New-Object System.Drawing.Point(10, 40)
$listPrograms.CheckOnClick = $true
foreach ($program in $config.settings.blockedPrograms) {
    $index = $listPrograms.Items.Add("$($program.name) ($($program.executable))")
    $listPrograms.SetItemChecked($index, [bool]$program.enabled)
}
$tabPrograms.Controls.Add($listPrograms)

# Add Program Button
$btnAddProgram = New-Object System.Windows.Forms.Button
$btnAddProgram.Text = "Add Program"
$btnAddProgram.Size = New-Object System.Drawing.Size(100, 30)
$btnAddProgram.Location = New-Object System.Drawing.Point(380, 40)
$btnAddProgram.Add_Click({
    $addForm = New-Object System.Windows.Forms.Form
    $addForm.Text = "Add Program"
    $addForm.Size = New-Object System.Drawing.Size(400, 200)
    $addForm.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterParent
    $addForm.FormBorderStyle = "FixedDialog"
    $addForm.MaximizeBox = $false
    $addForm.MinimizeBox = $false

    $lblName = New-Object System.Windows.Forms.Label
    $lblName.Text = "Program Name:"
    $lblName.Location = New-Object System.Drawing.Point(10, 20)
    $lblName.Size = New-Object System.Drawing.Size(100, 20)
    $addForm.Controls.Add($lblName)

    $txtName = New-Object System.Windows.Forms.TextBox
    $txtName.Location = New-Object System.Drawing.Point(120, 20)
    $txtName.Size = New-Object System.Drawing.Size(250, 20)
    $addForm.Controls.Add($txtName)

    $lblExe = New-Object System.Windows.Forms.Label
    $lblExe.Text = "Executable:"
    $lblExe.Location = New-Object System.Drawing.Point(10, 60)
    $lblExe.Size = New-Object System.Drawing.Size(100, 20)
    $addForm.Controls.Add($lblExe)

    $txtExe = New-Object System.Windows.Forms.TextBox
    $txtExe.Location = New-Object System.Drawing.Point(120, 60)
    $txtExe.Size = New-Object System.Drawing.Size(200, 20)
    $addForm.Controls.Add($txtExe)

    $btnBrowse = New-Object System.Windows.Forms.Button
    $btnBrowse.Text = "Browse"
    $btnBrowse.Location = New-Object System.Drawing.Point(330, 58)
    $btnBrowse.Size = New-Object System.Drawing.Size(60, 25)
    $btnBrowse.Add_Click({
        $openFile = New-Object System.Windows.Forms.OpenFileDialog
        $openFile.Filter = "Executable files (*.exe)|*.exe|All files (*.*)|*.*"
        $openFile.Title = "Select Program Executable"
        if ($openFile.ShowDialog() -eq "OK") {
            $txtExe.Text = [System.IO.Path]::GetFileName($openFile.FileName)
            if ([string]::IsNullOrWhiteSpace($txtName.Text)) {
                $txtName.Text = [System.IO.Path]::GetFileNameWithoutExtension($openFile.FileName)
            }
        }
    })
    $addForm.Controls.Add($btnBrowse)

    $btnOK = New-Object System.Windows.Forms.Button
    $btnOK.Text = "Add"
    $btnOK.Location = New-Object System.Drawing.Point(200, 120)
    $btnOK.Size = New-Object System.Drawing.Size(80, 30)
    $btnOK.Add_Click({
        if ([string]::IsNullOrWhiteSpace($txtName.Text) -or [string]::IsNullOrWhiteSpace($txtExe.Text)) {
            [System.Windows.Forms.MessageBox]::Show("Please fill in both name and executable.", "Validation", "OK", "Warning") | Out-Null
            return
        }
        
        $newProgram = @{
            name = $txtName.Text.Trim()
            executable = $txtExe.Text.Trim()
            enabled = $true
        }
        
        $config.settings.blockedPrograms += $newProgram
        $index = $listPrograms.Items.Add("$($newProgram.name) ($($newProgram.executable))")
        $listPrograms.SetItemChecked($index, $true)
        $addForm.Close()
    })
    $addForm.Controls.Add($btnOK)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = "Cancel"
    $btnCancel.Location = New-Object System.Drawing.Point(290, 120)
    $btnCancel.Size = New-Object System.Drawing.Size(80, 30)
    $btnCancel.Add_Click({ $addForm.Close() })
    $addForm.Controls.Add($btnCancel)

    $addForm.ShowDialog() | Out-Null
})
$tabPrograms.Controls.Add($btnAddProgram)

# Remove Program Button
$btnRemoveProgram = New-Object System.Windows.Forms.Button
$btnRemoveProgram.Text = "Remove"
$btnRemoveProgram.Size = New-Object System.Drawing.Size(100, 30)
$btnRemoveProgram.Location = New-Object System.Drawing.Point(380, 80)
$btnRemoveProgram.Add_Click({
    if ($listPrograms.SelectedIndex -ge 0) {
        $result = [System.Windows.Forms.MessageBox]::Show("Remove selected program?", "Confirm", "YesNo", "Question")
        if ($result -eq "Yes") {
            $selectedIndex = $listPrograms.SelectedIndex
            $listPrograms.Items.RemoveAt($selectedIndex)
            $config.settings.blockedPrograms = $config.settings.blockedPrograms | Where-Object { $_ -ne $config.settings.blockedPrograms[$selectedIndex] }
        }
    } else {
        [System.Windows.Forms.MessageBox]::Show("Please select a program to remove.", "Info", "OK", "Information") | Out-Null
    }
})
$tabPrograms.Controls.Add($btnRemoveProgram)
$tabControl.TabPages.Add($tabPrograms)

# Websites Tab
$tabWebsites = New-Object System.Windows.Forms.TabPage
$tabWebsites.Text = "Websites"
$lblWebsites = New-Object System.Windows.Forms.Label
$lblWebsites.Text = "Blocked Websites (domain):"
$lblWebsites.Location = New-Object System.Drawing.Point(10, 10)
$lblWebsites.Size = New-Object System.Drawing.Size(300, 25)
$lblWebsites.AutoSize = $false
$tabWebsites.Controls.Add($lblWebsites)
$listWebsites = New-Object System.Windows.Forms.CheckedListBox
$listWebsites.Size = New-Object System.Drawing.Size(300, 180)
$listWebsites.Location = New-Object System.Drawing.Point(10, 40)
$listWebsites.CheckOnClick = $true
foreach ($website in $config.settings.blockedWebsites) {
    $index = $listWebsites.Items.Add("$($website.name) ($($website.url))")
    $listWebsites.SetItemChecked($index, [bool]$website.enabled)
}
$tabWebsites.Controls.Add($listWebsites)

# Add Website Button
$btnAddWebsite = New-Object System.Windows.Forms.Button
$btnAddWebsite.Text = "Add Website"
$btnAddWebsite.Size = New-Object System.Drawing.Size(100, 30)
$btnAddWebsite.Location = New-Object System.Drawing.Point(330, 40)
$btnAddWebsite.Add_Click({
    $addForm = New-Object System.Windows.Forms.Form
    $addForm.Text = "Add Website"
    $addForm.Size = New-Object System.Drawing.Size(400, 180)
    $addForm.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterParent
    $addForm.FormBorderStyle = "FixedDialog"
    $addForm.MaximizeBox = $false
    $addForm.MinimizeBox = $false

    $lblName = New-Object System.Windows.Forms.Label
    $lblName.Text = "Website Name:"
    $lblName.Location = New-Object System.Drawing.Point(10, 20)
    $lblName.Size = New-Object System.Drawing.Size(100, 20)
    $addForm.Controls.Add($lblName)

    $txtName = New-Object System.Windows.Forms.TextBox
    $txtName.Location = New-Object System.Drawing.Point(120, 20)
    $txtName.Size = New-Object System.Drawing.Size(250, 20)
    $addForm.Controls.Add($txtName)

    $lblUrl = New-Object System.Windows.Forms.Label
    $lblUrl.Text = "Domain:"
    $lblUrl.Location = New-Object System.Drawing.Point(10, 60)
    $lblUrl.Size = New-Object System.Drawing.Size(100, 20)
    $addForm.Controls.Add($lblUrl)

    $txtUrl = New-Object System.Windows.Forms.TextBox
    $txtUrl.Location = New-Object System.Drawing.Point(120, 60)
    $txtUrl.Size = New-Object System.Drawing.Size(250, 20)
    $txtUrl.PlaceholderText = "example.com"
    $addForm.Controls.Add($txtUrl)

    $btnOK = New-Object System.Windows.Forms.Button
    $btnOK.Text = "Add"
    $btnOK.Location = New-Object System.Drawing.Point(200, 110)
    $btnOK.Size = New-Object System.Drawing.Size(80, 30)
    $btnOK.Add_Click({
        if ([string]::IsNullOrWhiteSpace($txtName.Text) -or [string]::IsNullOrWhiteSpace($txtUrl.Text)) {
            [System.Windows.Forms.MessageBox]::Show("Please fill in both name and domain.", "Validation", "OK", "Warning") | Out-Null
            return
        }
        
        $domain = $txtUrl.Text.Trim().ToLower()
        # Remove http/https prefix if present
        $domain = $domain -replace '^https?://', ''
        # Remove www prefix if present
        $domain = $domain -replace '^www\.', ''
        # Remove trailing slash if present
        $domain = $domain -replace '/$', ''
        
        $newWebsite = @{
            name = $txtName.Text.Trim()
            url = $domain
            enabled = $true
        }
        
        $config.settings.blockedWebsites += $newWebsite
        $index = $listWebsites.Items.Add("$($newWebsite.name) ($($newWebsite.url))")
        $listWebsites.SetItemChecked($index, $true)
        $addForm.Close()
    })
    $addForm.Controls.Add($btnOK)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = "Cancel"
    $btnCancel.Location = New-Object System.Drawing.Point(290, 110)
    $btnCancel.Size = New-Object System.Drawing.Size(80, 30)
    $btnCancel.Add_Click({ $addForm.Close() })
    $addForm.Controls.Add($btnCancel)

    $addForm.ShowDialog() | Out-Null
})
$tabWebsites.Controls.Add($btnAddWebsite)

# Remove Website Button
$btnRemoveWebsite = New-Object System.Windows.Forms.Button
$btnRemoveWebsite.Text = "Remove"
$btnRemoveWebsite.Size = New-Object System.Drawing.Size(100, 30)
$btnRemoveWebsite.Location = New-Object System.Drawing.Point(330, 80)
$btnRemoveWebsite.Add_Click({
    if ($listWebsites.SelectedIndex -ge 0) {
        $result = [System.Windows.Forms.MessageBox]::Show("Remove selected website?", "Confirm", "YesNo", "Question")
        if ($result -eq "Yes") {
            $selectedIndex = $listWebsites.SelectedIndex
            $listWebsites.Items.RemoveAt($selectedIndex)
            $config.settings.blockedWebsites = $config.settings.blockedWebsites | Where-Object { $_ -ne $config.settings.blockedWebsites[$selectedIndex] }
        }
    } else {
        [System.Windows.Forms.MessageBox]::Show("Please select a website to remove.", "Info", "OK", "Information") | Out-Null
    }
})
$tabWebsites.Controls.Add($btnRemoveWebsite)
$tabControl.TabPages.Add($tabWebsites)

# Time Tab
$tabTime = New-Object System.Windows.Forms.TabPage
$tabTime.Text = "Time Limit"


$chkTimeEnabled = New-Object System.Windows.Forms.CheckBox
$chkTimeEnabled.Text = "Enable time window"
$chkTimeEnabled.Location = New-Object System.Drawing.Point(10, 10)
$chkTimeEnabled.Size = New-Object System.Drawing.Size(200, 25)
$chkTimeEnabled.AutoSize = $false
$chkTimeEnabled.Checked = [bool]$config.settings.timeRestrictions.enabled
$tabTime.Controls.Add($chkTimeEnabled)

$lblTime = New-Object System.Windows.Forms.Label
$lblTime.Text = "Block from (HH:mm):"
$lblTime.Location = New-Object System.Drawing.Point(10, 45)
$lblTime.Size = New-Object System.Drawing.Size(140, 25)
$lblTime.AutoSize = $false
$tabTime.Controls.Add($lblTime)

$txtStart = New-Object System.Windows.Forms.TextBox
$txtStart.Size = New-Object System.Drawing.Size(80, 25)
$txtStart.Location = New-Object System.Drawing.Point(155, 45)
$txtStart.Text = $config.settings.timeRestrictions.blockStartTime
$tabTime.Controls.Add($txtStart)

$lblTo = New-Object System.Windows.Forms.Label
$lblTo.Text = "to (HH:mm):"
$lblTo.Location = New-Object System.Drawing.Point(250, 45)
$lblTo.Size = New-Object System.Drawing.Size(90, 25)
$lblTo.AutoSize = $false
$tabTime.Controls.Add($lblTo)

$txtEnd = New-Object System.Windows.Forms.TextBox
$txtEnd.Size = New-Object System.Drawing.Size(80, 25)
$txtEnd.Location = New-Object System.Drawing.Point(345, 45)
$txtEnd.Text = $config.settings.timeRestrictions.blockEndTime
$tabTime.Controls.Add($txtEnd)


$chkDailyEnabled = New-Object System.Windows.Forms.CheckBox
$chkDailyEnabled.Text = "Enable daily limit"
$chkDailyEnabled.Location = New-Object System.Drawing.Point(10, 90)
$chkDailyEnabled.Size = New-Object System.Drawing.Size(200, 25)
$chkDailyEnabled.AutoSize = $false
$chkDailyEnabled.Checked = [bool]$config.settings.dailyTimeLimit.enabled
$tabTime.Controls.Add($chkDailyEnabled)

$lblMax = New-Object System.Windows.Forms.Label
$lblMax.Text = "Max hours per day:"
$lblMax.Location = New-Object System.Drawing.Point(10, 125)
$lblMax.Size = New-Object System.Drawing.Size(140, 25)
$lblMax.AutoSize = $false
$tabTime.Controls.Add($lblMax)

$numMax = New-Object System.Windows.Forms.NumericUpDown
$numMax.Size = New-Object System.Drawing.Size(80, 25)
$numMax.Location = New-Object System.Drawing.Point(155, 125)
$numMax.Minimum = [decimal]0.5
$numMax.Maximum = [decimal]24
$numMax.DecimalPlaces = 1
$numMax.Increment = [decimal]0.5
$numMax.Value = [decimal]$config.settings.dailyTimeLimit.maxHoursPerDay
$tabTime.Controls.Add($numMax)

$tabControl.TabPages.Add($tabTime)

# Save Button

# Save Settings Button

# Save and Start Monitor Button
$btnSaveAndStart = New-Object System.Windows.Forms.Button
$btnSaveAndStart.Text = "Save && Start Monitor"
$btnSaveAndStart.Size = New-Object System.Drawing.Size(180, 40)
$btnSaveAndStart.Location = New-Object System.Drawing.Point(600, 450)
$btnSaveAndStart.Add_Click({
    # Validate HH:mm format if time window enabled
    if ($chkTimeEnabled.Checked) {
        $re = '^(?:[01]?[0-9]|2[0-3]):[0-5][0-9]$'
        if (-not ($txtStart.Text -match $re -and $txtEnd.Text -match $re)) {
            [System.Windows.Forms.MessageBox]::Show("Please enter valid time in HH:mm format.", "Validation", "OK", "Warning") | Out-Null
            return
        }
    }
    # Update config from UI
    for ($i=0; $i -lt $listPrograms.Items.Count; $i++) {
        $config.settings.blockedPrograms[$i].enabled = $listPrograms.GetItemChecked($i)
    }
    for ($i=0; $i -lt $listWebsites.Items.Count; $i++) {
        $config.settings.blockedWebsites[$i].enabled = $listWebsites.GetItemChecked($i)
    }
    $config.settings.timeRestrictions.enabled = [bool]$chkTimeEnabled.Checked
    $config.settings.timeRestrictions.blockStartTime = $txtStart.Text
    $config.settings.timeRestrictions.blockEndTime = $txtEnd.Text
    $config.settings.dailyTimeLimit.enabled = [bool]$chkDailyEnabled.Checked
    $config.settings.dailyTimeLimit.maxHoursPerDay = [double]$numMax.Value
    $config.lastUpdated = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss")
    $config | ConvertTo-Json -Depth 10 | Set-Content $configPath -Encoding UTF8
    # 執行 Setup-Scheduler.ps1 以管理員權限
    $setupScript = Join-Path $PSScriptRoot "..\scripts\Setup-Scheduler.ps1"
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "powershell.exe"
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$setupScript`""
    $psi.Verb = "runas"
    try {
        [System.Diagnostics.Process]::Start($psi) | Out-Null
        # 不再顯示 info 視窗
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Failed to start monitor as administrator. Please run manually.", "Error", "OK", "Error") | Out-Null
    }
})
$form.Controls.Add($btnSaveAndStart)

[void]$form.Controls.Add($tabControl)
[System.Windows.Forms.Application]::Run($form)