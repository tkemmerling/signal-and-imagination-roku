$null = New-Item -ItemType Directory -Force -Path (Join-Path $PSScriptRoot '../.local')
Add-Type -AssemblyName System.Windows.Forms
$form = New-Object System.Windows.Forms.Form
$form.Text = 'Signal and Imagination | TMDB'
$form.Width = 540
$form.Height = 180
$form.StartPosition = 'CenterScreen'
$label = New-Object System.Windows.Forms.Label
$label.Text = 'Paste your TMDB API Read Access Token here.'
$label.SetBounds(18, 15, 480, 26)
$inputBox = New-Object System.Windows.Forms.TextBox
$inputBox.UseSystemPasswordChar = $true
$inputBox.SetBounds(18, 45, 480, 28)
$save = New-Object System.Windows.Forms.Button
$save.Text = 'Save securely'
$save.SetBounds(350, 85, 148, 34)
$save.Add_Click({
    $token = $inputBox.Text.Trim()
    if ($token -notmatch '^[\w-]+\.[\w-]+\.[\w-]+$') {
        $label.Text = 'Use the long API Read Access Token from TMDB API settings.'
        return
    }
    $file = Join-Path $PSScriptRoot '..\.local\tmdb.dpapi'
    ConvertTo-SecureString $token -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -LiteralPath $file -ErrorAction Stop
    $form.Close()
})
$form.Controls.AddRange(@($label, $inputBox, $save))
$form.AcceptButton = $save
[void]$form.ShowDialog()
$form.Dispose()
