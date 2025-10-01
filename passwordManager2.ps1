Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# ----------------------------
# 数据文件路径
# ----------------------------
$DataFile = "$PSScriptRoot\accounts.json"
$global:accounts = @()

# ----------------------------
# 加载账户数据
# ----------------------------
function Load-Accounts {
    if (Test-Path $DataFile) {
        $json = Get-Content $DataFile -Raw | ConvertFrom-Json
        $global:accounts = @()
        foreach ($acc in $json) {
            $pwd = $acc.Password | ConvertTo-SecureString
            $global:accounts += [PSCustomObject]@{
                Name     = $acc.Name
                Username = $acc.Username
                Password = $pwd
            }
        }
    }
}

# ----------------------------
# 保存账户数据
# ----------------------------
function Save-Accounts {
    $json = @()
    foreach ($acc in $global:accounts) {
        $pwdText = $acc.Password | ConvertFrom-SecureString
        $json += [PSCustomObject]@{
            Name     = $acc.Name
            Username = $acc.Username
            Password = $pwdText
        }
    }
    $json | ConvertTo-Json | Set-Content $DataFile -Encoding UTF8
}

# ----------------------------
# 状态栏提示
# ----------------------------
# 全局变量存储定时器
$global:statusTimer = $null
function Show-Status([string]$message, [int]$timeout = 2000) {
    try {
        # 取消之前的定时器
        if ($null -ne $global:statusTimer) {
            $global:statusTimer.Stop()
        }
        
        $StatusBlock.Text = $message

        $global:statusTimer = New-Object System.Windows.Threading.DispatcherTimer
        $global:statusTimer.Interval = [System.TimeSpan]::FromMilliseconds($timeout)
        $global:statusTimer.Add_Tick({
            $StatusBlock.Text = ""
            $global:statusTimer.Stop()
            $global:statusTimer = $null
        })
        $global:statusTimer.Start()
    }
    catch {
        Write-Host "状态显示错误: $($_.Exception.Message)"
    }
}

function Copy-ToClipboard($text, $msg) {
    Set-Clipboard -Value $text
    Show-Status $msg
}

# ----------------------------
# 新增或更新账号
# ----------------------------
function Add-Account($name, $username, $password) {
    $securePwd = ConvertTo-SecureString $password -AsPlainText -Force
    $existing = $global:accounts | Where-Object { $_.Name -eq $name }
    if ($existing) {
        $existing.Username = $username
        $existing.Password = $securePwd
        Show-Status "账号 [$name] 已更新"
    } else {
        $global:accounts += [PSCustomObject]@{
            Name     = $name
            Username = $username
            Password = $securePwd
        }
        Show-Status "账号 [$name] 已新增"
    }
    Save-Accounts
    Render-Accounts $SearchBox.Text
}

# ----------------------------
# 删除账号
# ----------------------------
function Remove-Account($name) {
    $confirm = [System.Windows.MessageBox]::Show("确认要删除账号 [$name] 吗？","确认",4)
    if ($confirm -eq "Yes") {
        $global:accounts = $global:accounts | Where-Object { $_.Name -ne $name }
        Save-Accounts
        Render-Accounts $SearchBox.Text
        Show-Status "账号 [$name] 已删除"
    }
}

# ----------------------------
# 渲染账号列表（美化 + 高亮搜索）
# ----------------------------
function Render-Accounts($keyword) {
    $AccountPanel.Children.Clear()
    $filtered = $global:accounts | Where-Object { $_.Name -like "*$keyword*" -or $_.Username -like "*$keyword*" }

    foreach ($acc in $filtered) {
        # 外层容器 Border，绑定账号对象
        $panel = New-Object Windows.Controls.StackPanel
        $panel.Margin = "5"
        $panel.Orientation = "Vertical"

        $border = New-Object Windows.Controls.Border
        $border.Background = "#a5c6f0"  # 半透明蓝色
        $border.BorderBrush = "Gray"
        $border.CornerRadius = [System.Windows.CornerRadius]::new(8)
        $border.Child = $panel
        $border.Margin = "5"
        $border.Tag = $acc  # 绑定账号对象到外层容器

        # 账号名称高亮
        $label = New-Object Windows.Controls.TextBlock
        $label.FontWeight = "Bold"
        $label.Margin = "0,0,0,5"

        if ($keyword -ne "") {
            $nameText = $acc.Name
            $usernameText = $acc.Username
            $label.Inlines.Clear()

            $parts = $nameText -split ("(?i)"+[regex]::Escape($keyword))
            for ($i=0; $i -lt $parts.Count; $i++) {
                $run = New-Object Windows.Documents.Run $parts[$i]
                $label.Inlines.Add($run)
                if ($i -lt $parts.Count - 1) {
                    $runMatch = New-Object Windows.Documents.Run $keyword
                    $runMatch.Background = "Yellow"
                    $runMatch.FontWeight = "Bold"
                    $label.Inlines.Add($runMatch)
                }
            }
            $label.Inlines.Add((New-Object Windows.Documents.Run " - $usernameText"))
        } else {
            $label.Text = "$($acc.Name) - $($acc.Username)"
        }
        $panel.Children.Add($label)

        # 按钮面板
        $btnPanel = New-Object Windows.Controls.WrapPanel
        $btnPanel.Margin = "2"

        # 复制用户名按钮
        $btnUser = New-Object Windows.Controls.Button
        $btnUser.Content = "📋 用户名"
        $btnUser.Width = 80; $btnUser.Height = 25; $btnUser.Margin = "2"
        $btnUser.Add_Click({
            $parent = $_.Source
            while (-not $parent.Tag) { $parent = $parent.Parent }  # 往上查找最近绑定Tag的控件
            $accObj = $parent.Tag
            Copy-ToClipboard $accObj.Username "用户名已复制"
        })
        $btnPanel.Children.Add($btnUser)

        # 复制密码按钮
        $btnPwd = New-Object Windows.Controls.Button
        $btnPwd.Content = "🔑 密码"
        $btnPwd.Width = 80; $btnPwd.Height = 25; $btnPwd.Margin = "2"
        $btnPwd.Add_Click({
            $parent = $_.Source
            while (-not $parent.Tag) { $parent = $parent.Parent }
            $accObj = $parent.Tag
            if ($accObj.Password) {
                $plainPwd = [System.Net.NetworkCredential]::new("", $accObj.Password).Password
                Copy-ToClipboard $plainPwd "密码已复制"
            } else {
                Show-Status "密码为空"
            }
        })
        $btnPanel.Children.Add($btnPwd)

        # 删除按钮
        $btnDel = New-Object Windows.Controls.Button
        $btnDel.Content = "🗑 删除"
        $btnDel.Width = 80; $btnDel.Height = 25; $btnDel.Margin = "2"
        $btnDel.Foreground = "Red"
        $btnDel.Add_Click({
            $parent = $_.Source
            while (-not $parent.Tag) { $parent = $parent.Parent }
            $accObj = $parent.Tag
            Remove-Account $accObj.Name
        })
        $btnPanel.Children.Add($btnDel)

        $panel.Children.Add($btnPanel)
        $AccountPanel.Children.Add($border)
    }
}



# ----------------------------
# 新增账号窗口
# ----------------------------
function Show-AddWindow {
    $win = New-Object Windows.Window
    $win.Title = "新增账号"
    $win.Width = 300; $win.Height = 220
    $win.Owner = $Window
    $win.WindowStartupLocation = "CenterOwner"

    $stack = New-Object Windows.Controls.StackPanel
    $stack.Margin = "10"

    $stack.Children.Add((New-Object Windows.Controls.TextBlock -Property @{Text="账号名称"}))
    $tbName = New-Object Windows.Controls.TextBox; $tbName.Margin="5"; $stack.Children.Add($tbName)

    $stack.Children.Add((New-Object Windows.Controls.TextBlock -Property @{Text="用户名"}))
    $tbUser = New-Object Windows.Controls.TextBox; $tbUser.Margin="5"; $stack.Children.Add($tbUser)

    $stack.Children.Add((New-Object Windows.Controls.TextBlock -Property @{Text="密码"}))
    $tbPwd = New-Object Windows.Controls.PasswordBox; $tbPwd.Margin="5"; $stack.Children.Add($tbPwd)

    $btnAdd = New-Object Windows.Controls.Button
    $btnAdd.Content = "保存"; $btnAdd.Margin="5"
    $btnAdd.Add_Click({ Add-Account $tbName.Text $tbUser.Text $tbPwd.Password; $win.Close() })
    $stack.Children.Add($btnAdd)

    $win.Content = $stack
    $win.ShowDialog() | Out-Null
}

# ----------------------------
# 主窗口
# ----------------------------
$Window = New-Object Windows.Window
$Window.Title = "账号管理器"
$Window.Width = 400; $Window.Height = 600
$Window.Topmost = $true
$Window.WindowStartupLocation = "CenterScreen"

$root = New-Object Windows.Controls.DockPanel

# 搜索框
$SearchBox = New-Object Windows.Controls.TextBox
$SearchBox.Margin = "5"; $SearchBox.Text=""
$SearchBox.Add_TextChanged({ Render-Accounts $SearchBox.Text })
[Windows.Controls.DockPanel]::SetDock($SearchBox,"Top")
$root.Children.Add($SearchBox)

# 新增账号按钮
$btnNew = New-Object Windows.Controls.Button
$btnNew.Content = "➕ 新增账号"; $btnNew.Margin="5"
$btnNew.Add_Click({ Show-AddWindow })
[Windows.Controls.DockPanel]::SetDock($btnNew,"Top")
$root.Children.Add($btnNew)

# 状态栏
$StatusBlock = New-Object Windows.Controls.TextBlock
$StatusBlock.Margin = "5"
$StatusBlock.Foreground = "Green"
$StatusBlock.FontWeight = "Bold"
[Windows.Controls.DockPanel]::SetDock($StatusBlock, "Bottom")
$root.Children.Add($StatusBlock)

# 滚动面板
$scroll = New-Object Windows.Controls.ScrollViewer
$scroll.VerticalScrollBarVisibility="Auto"
$AccountPanel = New-Object Windows.Controls.StackPanel
$scroll.Content = $AccountPanel
$root.Children.Add($scroll)

$Window.Content = $root

# ----------------------------
# 托盘图标
# ----------------------------
$notifyIcon = New-Object System.Windows.Forms.NotifyIcon
$notifyIcon.Icon = [System.Drawing.SystemIcons]::Information
$notifyIcon.Text = "账号管理器"; $notifyIcon.Visible=$true

$menu = New-Object System.Windows.Forms.ContextMenu
$menuItemOpen = New-Object System.Windows.Forms.MenuItem "打开", { 
    $Window.Show(); 
    $Window.WindowState='Normal' 
}
$menuItemExit = New-Object System.Windows.Forms.MenuItem "退出", {
    $notifyIcon.Visible = $false
    $notifyIcon.Dispose()
    [System.Windows.Application]::Current.Shutdown()  # 完全退出 WPF 应用
}
$menu.MenuItems.Add($menuItemOpen); $menu.MenuItems.Add($menuItemExit)
$notifyIcon.ContextMenu = $menu

$Window.ShowInTaskbar = $true;
$Window.WindowState = 'Normal';
$Window.ResizeMode = 'CanResize';

# $Window.Add_StateChanged({ if ($Window.WindowState -eq 'Minimized') { $Window.Hide() } })

# ----------------------------
# 拖拽排序
# ----------------------------
# $draggedItem = $null
# $AccountPanel.Add_PreviewMouseLeftButtonDown({ $draggedItem=$_.Source })
# $AccountPanel.Add_PreviewMouseMove({
#     if ($draggedItem -ne $null -and [System.Windows.Input.Mouse]::LeftButton -eq "Pressed") {
#         $pos = $_.GetPosition($AccountPanel)
#         $targetIndex = [Math]::Floor($pos.Y / 70)
#         $children = @($AccountPanel.Children)
#         $dragIndex = $children.IndexOf($draggedItem)
#         if ($dragIndex -ne $targetIndex -and $targetIndex -ge 0 -and $targetIndex -lt $children.Count) {
#             $AccountPanel.Children.Remove($draggedItem)
#             $AccountPanel.Children.Insert($targetIndex,$draggedItem)
#             # 更新全局数组
#             $global:accounts = $AccountPanel.Children | ForEach-Object {
#                 $_.Child.Children[0].Text -replace " - .*","" | ForEach-Object { $global:accounts | Where-Object { $_.Name -eq $_ } }
#             }
#             Save-Accounts
#         }
#     }
# })
# $AccountPanel.Add_PreviewMouseLeftButtonUp({ $draggedItem=$null })

# ----------------------------
# 初始化
# ----------------------------
Load-Accounts
Render-Accounts ""

# 显示窗口
$Window.ShowDialog() | Out-Null
