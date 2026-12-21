use futures_util::{SinkExt, StreamExt};
use rand::Rng;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::fs;
use std::net::{IpAddr, SocketAddr, UdpSocket};
use std::path::PathBuf;
use std::process::Command;
use std::sync::Arc;
use sysinfo::System;
use tauri::{AppHandle, Emitter, State};
use tokio::net::TcpListener;
use tokio::sync::{mpsc, Mutex};
use tokio_tungstenite::tungstenite::Message;

const WS_PORT: u16 = 8765;
const DISCOVERY_PORT: u16 = 8766;
const CONFIG_FILE: &str = "stream_desk_config.json";

#[derive(Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DeckKeyConfig {
    pub id: String,
    pub title: String,
    pub kind: String, // button | knob | slider
    #[serde(default = "default_icon_name")]
    pub icon: String,
    #[serde(default)]
    pub icon_data: Option<String>,
    pub target: String,
    pub accent: String,
    pub value: f64,
}

fn default_icon_name() -> String {
    "auto".to_string()
}

#[derive(Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MacroBinding {
    pub id: String,
    pub label: String,
    pub action_type: String, // app | hotkey | webhook | script
    pub command: String,
}

#[derive(Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SoundClip {
    pub id: String,
    pub label: String,
    pub file_path: String,
}

#[derive(Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct PersistedConfig {
    require_pin: bool,
    keys: Vec<DeckKeyConfig>,
    macros: Vec<MacroBinding>,
    sounds: Vec<SoundClip>,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ClientInfo {
    pub id: String,
    pub remote_address: String,
    pub device_name: String,
    pub authenticated: bool,
}

#[derive(Clone, Serialize)]
pub struct LogEntry {
    pub time: String,
    pub category: String,
    pub message: String,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct AppStateSnapshot {
    pub host_name: String,
    pub port: u16,
    pub discovery_port: u16,
    pub pin: String,
    pub require_pin: bool,
    pub active_window: String,
    pub keys: Vec<DeckKeyConfig>,
    pub macros: Vec<MacroBinding>,
    pub sounds: Vec<SoundClip>,
    pub addresses: Vec<String>,
    pub clients: Vec<ClientInfo>,
    pub logs: Vec<LogEntry>,
}

pub(crate) struct ClientHandle {
    info: ClientInfo,
    tx: mpsc::UnboundedSender<Message>,
}

pub struct CompanionInner {
    pub host_name: String,
    pub pin: String,
    pub require_pin: bool,
    pub active_window: String,
    pub keys: Vec<DeckKeyConfig>,
    pub macros: Vec<MacroBinding>,
    pub sounds: Vec<SoundClip>,
    pub(crate) clients: HashMap<String, ClientHandle>,
    pub logs: Vec<LogEntry>,
}

fn default_keys() -> Vec<DeckKeyConfig> {
    vec![
        DeckKeyConfig {
            id: "app_youtube".into(),
            title: "YouTube".into(),
            kind: "button".into(),
            icon: "youtube".into(),
            icon_data: None,
            target: "App: https://youtube.com".into(),
            accent: "#ff0033".into(),
            value: 1.0,
        },
        DeckKeyConfig {
            id: "app_chrome".into(),
            title: "Chrome".into(),
            kind: "button".into(),
            icon: "chrome".into(),
            icon_data: None,
            target: "App: chrome.exe".into(),
            accent: "#4285f4".into(),
            value: 1.0,
        },
        DeckKeyConfig {
            id: "app_obs".into(),
            title: "OBS".into(),
            kind: "button".into(),
            icon: "obs".into(),
            icon_data: None,
            target: "App: obs64.exe".into(),
            accent: "#3b82f6".into(),
            value: 1.0,
        },
        DeckKeyConfig {
            id: "app_discord".into(),
            title: "Discord".into(),
            kind: "button".into(),
            icon: "discord".into(),
            icon_data: None,
            target: "App: Discord.exe".into(),
            accent: "#8b5cf6".into(),
            value: 1.0,
        },
        DeckKeyConfig {
            id: "app_spotify".into(),
            title: "Spotify".into(),
            kind: "button".into(),
            icon: "spotify".into(),
            icon_data: None,
            target: "App: spotify.exe".into(),
            accent: "#22c55e".into(),
            value: 1.0,
        },
        DeckKeyConfig {
            id: "mic_mute".into(),
            title: "Mic Mute".into(),
            kind: "button".into(),
            icon: "mic".into(),
            icon_data: None,
            target: "Audio: MuteAll".into(),
            accent: "#22c55e".into(),
            value: 1.0,
        },
        DeckKeyConfig {
            id: "media_play".into(),
            title: "Play/Pause".into(),
            kind: "button".into(),
            icon: "play".into(),
            icon_data: None,
            target: "Media: PlayPause".into(),
            accent: "#f1f3f5".into(),
            value: 1.0,
        },
        DeckKeyConfig {
            id: "media_next".into(),
            title: "Next".into(),
            kind: "button".into(),
            icon: "next".into(),
            icon_data: None,
            target: "Media: NextTrack".into(),
            accent: "#f1f3f5".into(),
            value: 1.0,
        },
        DeckKeyConfig {
            id: "macro_screenshot".into(),
            title: "Screenshot".into(),
            kind: "button".into(),
            icon: "camera".into(),
            icon_data: None,
            target: "Hotkey: {PRTSC}".into(),
            accent: "#f97316".into(),
            value: 1.0,
        },
        DeckKeyConfig {
            id: "knob_master".into(),
            title: "Volume".into(),
            kind: "knob".into(),
            icon: "volume".into(),
            icon_data: None,
            target: "Audio: Master".into(),
            accent: "#3b82f6".into(),
            value: 0.78,
        },
    ]
}

fn default_macros() -> Vec<MacroBinding> {
    vec![
        MacroBinding {
            id: "app_obs".into(),
            label: "Launch / Focus OBS".into(),
            action_type: "app".into(),
            command: "obs64.exe".into(),
        },
        MacroBinding {
            id: "app_discord".into(),
            label: "Launch Discord".into(),
            action_type: "app".into(),
            command: "Discord.exe".into(),
        },
        MacroBinding {
            id: "macro_screenshot".into(),
            label: "Snipping Screenshot".into(),
            action_type: "hotkey".into(),
            command: "{PRTSC}".into(),
        },
        MacroBinding {
            id: "rgb_bg".into(),
            label: "WLED / Smart Light Webhook".into(),
            action_type: "webhook".into(),
            command: "http://192.168.1.50/win&T=2".into(),
        },
    ]
}

fn default_sounds() -> Vec<SoundClip> {
    vec![
        SoundClip {
            id: "sfx_horn".into(),
            label: "Hype Horn".into(),
            file_path: String::new(),
        },
        SoundClip {
            id: "sfx_rimshot".into(),
            label: "Rimshot".into(),
            file_path: String::new(),
        },
        SoundClip {
            id: "sfx_applause".into(),
            label: "Applause".into(),
            file_path: String::new(),
        },
        SoundClip {
            id: "sfx_bruh".into(),
            label: "Vine Boom".into(),
            file_path: String::new(),
        },
    ]
}

fn config_path() -> PathBuf {
    #[cfg(target_os = "windows")]
    if let Ok(appdata) = std::env::var("APPDATA") {
        let dir = PathBuf::from(appdata).join("com.streamdesk.desktop");
        let _ = fs::create_dir_all(&dir);
        return dir.join(CONFIG_FILE);
    }
    #[cfg(not(target_os = "windows"))]
    if let Ok(home) = std::env::var("HOME") {
        let dir = PathBuf::from(home).join(".config").join("stream_desk");
        let _ = fs::create_dir_all(&dir);
        return dir.join(CONFIG_FILE);
    }
    PathBuf::from(CONFIG_FILE)
}

fn load_persisted() -> Option<PersistedConfig> {
    let raw = fs::read_to_string(config_path()).ok()?;
    serde_json::from_str(&raw).ok()
}

fn save_persisted(inner: &CompanionInner) {
    let cfg = PersistedConfig {
        require_pin: inner.require_pin,
        keys: inner.keys.clone(),
        macros: inner.macros.clone(),
        sounds: inner.sounds.clone(),
    };
    if let Ok(json) = serde_json::to_string_pretty(&cfg) {
        let _ = fs::write(config_path(), json);
    }
}

impl CompanionInner {
    fn new() -> Self {
        let loaded = load_persisted();
        Self {
            host_name: System::host_name().unwrap_or_else(|| "STUDIO-PC".to_string()),
            pin: generate_pin(),
            require_pin: loaded.as_ref().map(|c| c.require_pin).unwrap_or(true),
            active_window: "Desktop".to_string(),
            keys: loaded.as_ref().map(|c| c.keys.clone()).unwrap_or_else(default_keys),
            macros: loaded.as_ref().map(|c| c.macros.clone()).unwrap_or_else(default_macros),
            sounds: loaded.map(|c| c.sounds).unwrap_or_else(default_sounds),
            clients: HashMap::new(),
            logs: Vec::new(),
        }
    }

    fn snapshot(&self) -> AppStateSnapshot {
        AppStateSnapshot {
            host_name: self.host_name.clone(),
            port: WS_PORT,
            discovery_port: DISCOVERY_PORT,
            pin: self.pin.clone(),
            require_pin: self.require_pin,
            active_window: self.active_window.clone(),
            keys: self.keys.clone(),
            macros: self.macros.clone(),
            sounds: self.sounds.clone(),
            addresses: local_ipv4_addresses(WS_PORT),
            clients: self.clients.values().map(|c| c.info.clone()).collect(),
            logs: self.logs.clone(),
        }
    }
}

pub type SharedState = Arc<Mutex<CompanionInner>>;

fn generate_pin() -> String {
    let mut rng = rand::thread_rng();
    rng.gen_range(100_000..=999_999).to_string()
}

fn current_hms() -> String {
    let secs = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    let h = (secs / 3600) % 24;
    let m = (secs / 60) % 60;
    let s = secs % 60;
    format!("{:02}:{:02}:{:02}", h, m, s)
}

fn local_ipv4_addresses(port: u16) -> Vec<String> {
    let mut out = Vec::new();
    #[cfg(target_os = "windows")]
    {
        if let Ok(output) = Command::new("powershell")
            .args([
                "-NoProfile",
                "-Command",
                "Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -ExpandProperty IPAddress",
            ])
            .output()
        {
            if let Ok(text) = String::from_utf8(output.stdout) {
                for line in text.lines() {
                    let ip = line.trim();
                    if !ip.is_empty() {
                        let entry = format!("{}:{}", ip, port);
                        if !out.contains(&entry) {
                            out.push(entry);
                        }
                    }
                }
            }
        }
    }
    if out.is_empty() {
        if let Ok(socket) = UdpSocket::bind("0.0.0.0:0") {
            if socket.connect("8.8.8.8:80").is_ok() {
                if let Ok(addr) = socket.local_addr() {
                    if let IpAddr::V4(v4) = addr.ip() {
                        if !v4.is_loopback() {
                            out.push(format!("{}:{}", v4, port));
                        }
                    }
                }
            }
        }
    }
    out
}

async fn push_log(state: &SharedState, app: &AppHandle, category: &str, message: String) {
    let entry = LogEntry {
        time: current_hms(),
        category: category.to_string(),
        message,
    };
    {
        let mut guard = state.lock().await;
        guard.logs.insert(0, entry.clone());
        if guard.logs.len() > 100 {
            guard.logs.truncate(100);
        }
    }
    let _ = app.emit("companion-log", entry);
}

#[cfg(target_os = "windows")]
mod win32_native {
    use std::ffi::OsStr;
    use std::os::windows::ffi::OsStrExt;

    #[link(name = "shell32")]
    extern "system" {
        fn ShellExecuteW(
            hwnd: *mut std::ffi::c_void,
            lp_operation: *const u16,
            lp_file: *const u16,
            lp_parameters: *const u16,
            lp_directory: *const u16,
            n_show_cmd: i32,
        ) -> isize;
    }

    #[link(name = "user32")]
    extern "system" {
        fn keybd_event(b_vk: u8, b_scan: u8, dw_flags: u32, dw_extra_info: usize);
    }

    #[link(name = "winmm")]
    extern "system" {
        fn mciSendStringW(
            lpsz_command: *const u16,
            lpsz_return_string: *mut u16,
            cch_return: u32,
            hwnd_callback: *mut std::ffi::c_void,
        ) -> u32;
    }

    fn to_wide(s: &str) -> Vec<u16> {
        OsStr::new(s).encode_wide().chain(std::iter::once(0)).collect()
    }

    pub fn shell_open(target: &str) {
        let op = to_wide("open");
        let file = to_wide(target);
        unsafe {
            ShellExecuteW(
                std::ptr::null_mut(),
                op.as_ptr(),
                file.as_ptr(),
                std::ptr::null(),
                std::ptr::null(),
                1, // SW_SHOWNORMAL
            );
        }
    }

    pub fn tap_vk(vk_code: u8) {
        unsafe {
            keybd_event(vk_code, 0, 0, 0);
            keybd_event(vk_code, 0, 2, 0); // KEYEVENTF_KEYUP
        }
    }

    pub fn play_audio(path: &str) {
        let alias = "sd_sfx";
        let close_cmd = to_wide(&format!("close {}", alias));
        let open_cmd = to_wide(&format!("open \"{}\" alias {}", path, alias));
        let play_cmd = to_wide(&format!("play {} from 0", alias));
        unsafe {
            mciSendStringW(close_cmd.as_ptr(), std::ptr::null_mut(), 0, std::ptr::null_mut());
            if mciSendStringW(open_cmd.as_ptr(), std::ptr::null_mut(), 0, std::ptr::null_mut()) == 0 {
                mciSendStringW(play_cmd.as_ptr(), std::ptr::null_mut(), 0, std::ptr::null_mut());
            }
        }
    }
}

#[cfg(target_os = "windows")]
fn tap_windows_vk(vk_code: u8) {
    win32_native::tap_vk(vk_code);
}

#[cfg(target_os = "windows")]
fn play_audio_file(path: &str) {
    win32_native::play_audio(path);
}

#[cfg(target_os = "windows")]
fn detect_active_window() -> String {
    let ps = "$p = Get-Process | Where-Object {$_.MainWindowHandle -ne 0} | Sort-Object CPU -Descending | Select-Object -First 1 -ExpandProperty ProcessName; if ($p) { $p } else { 'Desktop' }";
    Command::new("powershell")
        .args(["-NoProfile", "-Command", ps])
        .output()
        .ok()
        .and_then(|o| String::from_utf8(o.stdout).ok())
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "Desktop".to_string())
}

#[cfg(not(target_os = "windows"))]
fn detect_active_window() -> String {
    "Desktop".to_string()
}

fn launch_windows_target(trimmed: &str) {
    #[cfg(target_os = "windows")]
    {
        win32_native::shell_open(trimmed);
    }
}

fn execute_macro(binding: &MacroBinding) -> String {
    let cmd = binding.command.trim();
    if cmd.is_empty() {
        return format!("Macro \"{}\" has no command", binding.label);
    }

    #[cfg(target_os = "windows")]
    match binding.action_type.as_str() {
        "app" => {
            launch_windows_target(cmd);
            return format!("Launched {}", cmd);
        }
        "hotkey" => {
            let ps = format!(
                "Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.SendKeys]::SendWait('{}')",
                cmd.replace('\'', "''")
            );
            let _ = Command::new("powershell").args(["-NoProfile", "-Command", &ps]).spawn();
            return format!("Sent hotkey {}", cmd);
        }
        "webhook" => {
            let ps = format!(
                "Invoke-WebRequest -Uri '{}' -UseBasicParsing -TimeoutSec 3 | Out-Null",
                cmd.replace('\'', "''")
            );
            let _ = Command::new("powershell").args(["-NoProfile", "-Command", &ps]).spawn();
            return format!("Fired webhook {}", cmd);
        }
        "script" => {
            let _ = Command::new("powershell").args(["-NoProfile", "-Command", cmd]).spawn();
            return format!("Ran script for {}", binding.label);
        }
        _ => {}
    }

    format!("Executed {}", binding.label)
}

fn execute_pc_action(
    id: &str,
    title: &str,
    target: Option<&str>,
    value: Option<f64>,
    macros: &[MacroBinding],
    sounds: &[SoundClip],
) -> String {
    // 1. Check custom Soundboard clips mapped on PC
    if let Some(clip) = sounds.iter().find(|s| s.id == id) {
        if !clip.file_path.trim().is_empty() {
            #[cfg(target_os = "windows")]
            play_audio_file(clip.file_path.trim());
            return format!("Playing sound \"{}\"", clip.label);
        }
    }

    // 2. Execute explicit target sent from Phone / Phone Layout first
    let cmd = target.unwrap_or("").trim();

    #[cfg(target_os = "windows")]
    if !cmd.is_empty() {
        let vk = match cmd {
            "Media: PlayPause" => Some(0xB3),
            "Media: NextTrack" => Some(0xB0),
            "Media: PreviousTrack" => Some(0xB1),
            "Audio: MuteAll" => Some(0xAD),
            "Audio: VolumeUp" | "Hotkey: VolumeUp" => Some(0xAF),
            "Audio: VolumeDown" | "Hotkey: VolumeDown" => Some(0xAE),
            "Hotkey: PrintScreen" | "Hotkey: {PRTSC}" => Some(0x2C),
            _ => None,
        };

        if let Some(code) = vk {
            tap_windows_vk(code);
            return format!("Triggered {}", cmd);
        }

        if let Some(app_name) = cmd.strip_prefix("App:") {
            let trimmed = app_name.trim();
            if !trimmed.is_empty() {
                launch_windows_target(trimmed);
                return format!("Launched {}", trimmed);
            }
        }

        if let Some(keys) = cmd.strip_prefix("Hotkey:") {
            let trimmed = keys.trim();
            if !trimmed.is_empty() {
                let ps = format!(
                    "Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.SendKeys]::SendWait('{}')",
                    trimmed.replace('\'', "''")
                );
                let _ = Command::new("powershell").args(["-NoProfile", "-Command", &ps]).spawn();
                return format!("Sent hotkey {}", trimmed);
            }
        }
    }

    // 3. Fallback to custom Macro bindings mapped on PC by ID
    if let Some(binding) = macros.iter().find(|m| m.id == id) {
        return execute_macro(binding);
    }

    #[cfg(target_os = "windows")]
    if id == "deafen" {
        tap_windows_vk(0xAD);
        return "Triggered Audio: MuteAll".to_string();
    }

    if let Some(v) = value {
        return format!("Set {} to {}%", title, (v * 100.0).round() as i32);
    }
    if cmd.is_empty() {
        format!("Executed {}", title)
    } else {
        format!("Executed {} ({})", title, cmd)
    }
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct InstalledAppInfo {
    pub name: String,
    pub path: String,
    pub icon_data: Option<String>,
}

#[cfg(target_os = "windows")]
fn extract_windows_icon_base64(path: &str) -> Option<String> {
    let trimmed = path.trim();
    let escaped = trimmed.replace('\'', "''");
    // If it's a web URL (e.g. https://youtube.com), download its high-res icon
    if trimmed.starts_with("http://") || trimmed.starts_with("https://") {
        let ps = format!(
            r#"
try {{
  $uri = [Uri]'{}'
  $iconUrl = "https://www.google.com/s2/favicons?sz=128&domain=$($uri.Host)"
  $bytes = (Invoke-WebRequest -Uri $iconUrl -UseBasicParsing -TimeoutSec 4).Content
  if ($bytes.Length -gt 0) {{
    $b64 = [Convert]::ToBase64String($bytes)
    Write-Output "data:image/png;base64,$b64"
  }}
}} catch {{}}
"#,
            escaped
        );
        let out = Command::new("powershell")
            .args(["-NoProfile", "-Command", &ps])
            .output()
            .ok()?;
        let s = String::from_utf8_lossy(&out.stdout).trim().to_string();
        if s.starts_with("data:image/png;base64,") {
            return Some(s);
        }
        return None;
    }

    let ps = format!(
        r#"
Add-Type -AssemblyName System.Drawing
$p = '{}'
if ($p -like '*.lnk') {{
  $sh = New-Object -ComObject WScript.Shell
  $target = $sh.CreateShortcut($p).TargetPath
  if ($target -and (Test-Path $target)) {{ $p = $target }}
}} elseif ($p -like '*.url') {{
  $iconLine = Get-Content $p -ErrorAction SilentlyContinue | Where-Object {{ $_ -match '^IconFile=' }} | Select-Object -First 1
  if ($iconLine) {{ $p = $iconLine -replace '^IconFile=','' }}
}}
if (-not (Test-Path $p)) {{
  $cmd = Get-Command $p -ErrorAction SilentlyContinue
  if ($cmd) {{ $p = $cmd.Source }}
}}
if (Test-Path $p) {{
  $ico = [System.Drawing.Icon]::ExtractAssociatedIcon($p)
  if ($ico) {{
    $bmp = $ico.ToBitmap()
    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $b64 = [Convert]::ToBase64String($ms.ToArray())
    Write-Output "data:image/png;base64,$b64"
  }}
}}
"#,
        escaped
    );
    let out = Command::new("powershell")
        .args(["-NoProfile", "-Command", &ps])
        .output()
        .ok()?;
    let s = String::from_utf8_lossy(&out.stdout).trim().to_string();
    if s.starts_with("data:image/png;base64,") {
        Some(s)
    } else {
        None
    }
}

#[tauri::command]
async fn extract_app_icon(path: String) -> Result<Option<String>, String> {
    #[cfg(target_os = "windows")]
    {
        let res = tokio::task::spawn_blocking(move || extract_windows_icon_base64(&path))
            .await
            .map_err(|e| e.to_string())?;
        return Ok(res);
    }
    #[cfg(not(target_os = "windows"))]
    Ok(None)
}

#[tauri::command]
async fn browse_app() -> Result<Option<InstalledAppInfo>, String> {
    #[cfg(target_os = "windows")]
    {
        let out = tokio::task::spawn_blocking(|| {
            let ps = r#"
Add-Type -AssemblyName System.Windows.Forms
$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Title = 'Select Application or Shortcut'
$dlg.Filter = 'Applications (*.exe;*.lnk;*.bat;*.cmd;*.url)|*.exe;*.lnk;*.bat;*.cmd;*.url|All files (*.*)|*.*'
if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
  Write-Output $dlg.FileName
}
"#;
            Command::new("powershell")
                .args(["-NoProfile", "-STA", "-Command", ps])
                .output()
        })
        .await
        .map_err(|e| e.to_string())?
        .map_err(|e| e.to_string())?;

        let selected = String::from_utf8_lossy(&out.stdout).trim().to_string();
        if selected.is_empty() {
            return Ok(None);
        }
        let name = std::path::Path::new(&selected)
            .file_stem()
            .and_then(|s| s.to_str())
            .unwrap_or("App")
            .to_string();
        let icon_path = selected.clone();
        let icon_data = tokio::task::spawn_blocking(move || extract_windows_icon_base64(&icon_path))
            .await
            .ok()
            .flatten();
        return Ok(Some(InstalledAppInfo {
            name,
            path: selected,
            icon_data,
        }));
    }
    #[cfg(not(target_os = "windows"))]
    Ok(None)
}

#[tauri::command]
async fn browse_sound_file() -> Result<Option<String>, String> {
    #[cfg(target_os = "windows")]
    {
        let out = tokio::task::spawn_blocking(|| {
            let ps = r#"
Add-Type -AssemblyName System.Windows.Forms
$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Title = 'Select Soundboard Audio File'
$dlg.Filter = 'Audio Files (*.mp3;*.wav;*.m4a)|*.mp3;*.wav;*.m4a|All files (*.*)|*.*'
if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
  Write-Output $dlg.FileName
}
"#;
            Command::new("powershell")
                .args(["-NoProfile", "-STA", "-Command", ps])
                .output()
        })
        .await
        .map_err(|e| e.to_string())?
        .map_err(|e| e.to_string())?;

        let selected = String::from_utf8_lossy(&out.stdout).trim().to_string();
        if selected.is_empty() {
            return Ok(None);
        }
        return Ok(Some(selected));
    }
    #[cfg(not(target_os = "windows"))]
    Ok(None)
}

#[tauri::command]
async fn list_installed_apps() -> Result<Vec<InstalledAppInfo>, String> {
    #[cfg(target_os = "windows")]
    {
        let out = tokio::task::spawn_blocking(|| {
            let ps = r#"
$dirs = @(
  "$env:ProgramData\Microsoft\Windows\Start Menu\Programs",
  "$env:AppData\Microsoft\Windows\Start Menu\Programs"
)
$items = Get-ChildItem -Path $dirs -Recurse -Include *.lnk,*.url -ErrorAction SilentlyContinue |
  Where-Object { $_.BaseName -notmatch 'Uninstall|Help|Readme|Manual|Website' } |
  Sort-Object BaseName -Unique |
  Select-Object -First 120
foreach ($item in $items) {
  Write-Output "$($item.BaseName)|$($item.FullName)"
}
"#;
            Command::new("powershell")
                .args(["-NoProfile", "-Command", ps])
                .output()
        })
        .await
        .map_err(|e| e.to_string())?
        .map_err(|e| e.to_string())?;

        let text = String::from_utf8_lossy(&out.stdout);
        let mut apps = Vec::new();
        for line in text.lines() {
            if let Some((name, path)) = line.split_once('|') {
                let n = name.trim();
                let p = path.trim();
                if !n.is_empty() && !p.is_empty() {
                    apps.push(InstalledAppInfo {
                        name: n.to_string(),
                        path: p.to_string(),
                        icon_data: None,
                    });
                }
            }
        }
        return Ok(apps);
    }
    #[cfg(not(target_os = "windows"))]
    Ok(Vec::new())
}

#[tauri::command]
async fn get_state(state: State<'_, SharedState>) -> Result<AppStateSnapshot, String> {
    let guard = state.lock().await;
    Ok(guard.snapshot())
}

#[tauri::command]
async fn regenerate_pin(state: State<'_, SharedState>, app: AppHandle) -> Result<String, String> {
    let next = {
        let mut guard = state.lock().await;
        guard.pin = generate_pin();
        guard.pin.clone()
    };
    push_log(&state, &app, "AUTH", format!("Generated new 6-digit pairing code: {}", next)).await;
    Ok(next)
}

#[tauri::command]
async fn set_require_pin(
    state: State<'_, SharedState>,
    app: AppHandle,
    require: bool,
) -> Result<bool, String> {
    {
        let mut guard = state.lock().await;
        guard.require_pin = require;
        save_persisted(&guard);
    }
    push_log(&state, &app, "AUTH", format!("Require Pairing Code: {}", require)).await;
    Ok(require)
}

fn broadcast_layout(guard: &CompanionInner) {
    let payload = json!({
        "type": "sync_layout",
        "keys": guard.keys,
    })
    .to_string();
    for client in guard.clients.values() {
        if client.info.authenticated {
            let _ = client.tx.send(Message::Text(payload.clone().into()));
        }
    }
}

#[tauri::command]
async fn save_key(
    state: State<'_, SharedState>,
    app: AppHandle,
    mut key: DeckKeyConfig,
) -> Result<Vec<DeckKeyConfig>, String> {
    #[cfg(target_os = "windows")]
    if key.icon_data.is_none() {
        if let Some(app_target) = key.target.strip_prefix("App:") {
            let trimmed = app_target.trim().to_string();
            if !trimmed.is_empty() {
                key.icon_data = tokio::task::spawn_blocking(move || extract_windows_icon_base64(&trimmed))
                    .await
                    .ok()
                    .flatten();
            }
        }
    }

    let keys = {
        let mut guard = state.lock().await;
        if let Some(existing) = guard.keys.iter_mut().find(|k| k.id == key.id) {
            *existing = key.clone();
        } else {
            guard.keys.push(key.clone());
        }
        save_persisted(&guard);
        broadcast_layout(&guard);
        guard.keys.clone()
    };
    push_log(&state, &app, "INFO", format!("Saved & synced key \"{}\"", key.title)).await;
    Ok(keys)
}

#[tauri::command]
async fn delete_key(
    state: State<'_, SharedState>,
    app: AppHandle,
    id: String,
) -> Result<Vec<DeckKeyConfig>, String> {
    let keys = {
        let mut guard = state.lock().await;
        guard.keys.retain(|k| k.id != id);
        save_persisted(&guard);
        broadcast_layout(&guard);
        guard.keys.clone()
    };
    push_log(&state, &app, "INFO", format!("Removed & synced key {}", id)).await;
    Ok(keys)
}

#[tauri::command]
async fn save_macro(
    state: State<'_, SharedState>,
    app: AppHandle,
    macro_item: MacroBinding,
) -> Result<Vec<MacroBinding>, String> {
    let macros = {
        let mut guard = state.lock().await;
        if let Some(existing) = guard.macros.iter_mut().find(|m| m.id == macro_item.id) {
            *existing = macro_item.clone();
        } else {
            guard.macros.push(macro_item.clone());
        }
        save_persisted(&guard);
        guard.macros.clone()
    };
    push_log(&state, &app, "INFO", format!("Saved PC macro \"{}\"", macro_item.label)).await;
    Ok(macros)
}

#[tauri::command]
async fn delete_macro(
    state: State<'_, SharedState>,
    app: AppHandle,
    id: String,
) -> Result<Vec<MacroBinding>, String> {
    let macros = {
        let mut guard = state.lock().await;
        guard.macros.retain(|m| m.id != id);
        save_persisted(&guard);
        guard.macros.clone()
    };
    push_log(&state, &app, "INFO", format!("Deleted macro {}", id)).await;
    Ok(macros)
}

#[tauri::command]
async fn save_sound(
    state: State<'_, SharedState>,
    app: AppHandle,
    sound: SoundClip,
) -> Result<Vec<SoundClip>, String> {
    let sounds = {
        let mut guard = state.lock().await;
        if let Some(existing) = guard.sounds.iter_mut().find(|s| s.id == sound.id) {
            *existing = sound.clone();
        } else {
            guard.sounds.push(sound.clone());
        }
        save_persisted(&guard);
        guard.sounds.clone()
    };
    push_log(&state, &app, "INFO", format!("Updated soundboard clip \"{}\"", sound.label)).await;
    Ok(sounds)
}

#[tauri::command]
async fn allow_firewall_ports(state: State<'_, SharedState>, app: AppHandle) -> Result<bool, String> {
    #[cfg(target_os = "windows")]
    let ok = Command::new("netsh")
        .args([
            "advfirewall",
            "firewall",
            "add",
            "rule",
            "name=Stream Desk Companion",
            "dir=in",
            "action=allow",
            "protocol=TCP",
            &format!("localport={}", WS_PORT),
        ])
        .output()
        .map(|o| o.status.success())
        .unwrap_or(false);

    #[cfg(not(target_os = "windows"))]
    let ok = true;

    push_log(
        &state,
        &app,
        if ok { "INFO" } else { "ERROR" },
        if ok {
            format!("Added Windows Firewall rule for TCP port {}", WS_PORT)
        } else {
            "Firewall rule requires Administrator privileges".to_string()
        },
    )
    .await;
    Ok(ok)
}

#[tauri::command]
async fn setup_usb(state: State<'_, SharedState>, app: AppHandle) -> Result<bool, String> {
    let ok = Command::new("adb")
        .args(["reverse", &format!("tcp:{}", WS_PORT), &format!("tcp:{}", WS_PORT)])
        .output()
        .map(|o| o.status.success())
        .unwrap_or(false);

    push_log(
        &state,
        &app,
        if ok { "INFO" } else { "ERROR" },
        if ok {
            format!("USB Cable (ADB reverse) ready on tcp:{}", WS_PORT)
        } else {
            "ADB reverse failed: connect phone with USB Debugging enabled".to_string()
        },
    )
    .await;

    Ok(ok)
}

#[tauri::command]
async fn disconnect_client(
    state: State<'_, SharedState>,
    app: AppHandle,
    id: String,
) -> Result<(), String> {
    let removed = {
        let mut guard = state.lock().await;
        guard.clients.remove(&id)
    };
    if let Some(handle) = removed {
        let _ = handle.tx.send(Message::Close(None));
        push_log(
            &state,
            &app,
            "AUTH",
            format!("Disconnected {} ({})", handle.info.device_name, handle.info.remote_address),
        )
        .await;
        let _ = app.emit("companion-clients", ());
    }
    Ok(())
}

#[tauri::command]
async fn clear_logs(state: State<'_, SharedState>) -> Result<(), String> {
    let mut guard = state.lock().await;
    guard.logs.clear();
    Ok(())
}

async fn run_ws_server(state: SharedState, app: AppHandle) {
    let listener = match TcpListener::bind(("0.0.0.0", WS_PORT)).await {
        Ok(l) => {
            push_log(&state, &app, "INFO", format!("WebSocket server listening on port {}", WS_PORT)).await;
            l
        }
        Err(e) => {
            push_log(&state, &app, "ERROR", format!("Failed to bind port {}: {}", WS_PORT, e)).await;
            return;
        }
    };

    let mut counter: u64 = 0;
    while let Ok((stream, addr)) = listener.accept().await {
        counter += 1;
        let client_id = format!("client_{}", counter);
        let state_clone = state.clone();
        let app_clone = app.clone();
        tokio::spawn(async move {
            handle_ws_client(stream, addr, client_id, state_clone, app_clone).await;
        });
    }
}

async fn handle_ws_client(
    stream: tokio::net::TcpStream,
    addr: SocketAddr,
    client_id: String,
    state: SharedState,
    app: AppHandle,
) {
    let ws_stream = match tokio_tungstenite::accept_async(stream).await {
        Ok(ws) => ws,
        Err(_) => return,
    };

    let (mut write, mut read) = ws_stream.split();
    let (tx, mut rx) = mpsc::unbounded_channel::<Message>();

    let (host_name, require_pin) = {
        let mut guard = state.lock().await;
        let info = ClientInfo {
            id: client_id.clone(),
            remote_address: addr.ip().to_string(),
            device_name: "Mobile Device".to_string(),
            authenticated: !guard.require_pin,
        };
        guard.clients.insert(
            client_id.clone(),
            ClientHandle {
                info,
                tx: tx.clone(),
            },
        );
        (guard.host_name.clone(), guard.require_pin)
    };

    let _ = app.emit("companion-clients", ());
    push_log(&state, &app, "AUTH", format!("Client connected from {}", addr.ip())).await;

    let hello = json!({
        "type": "hello",
        "hostName": host_name,
        "port": WS_PORT,
        "requirePin": require_pin,
        "authenticated": !require_pin,
    });
    let _ = tx.send(Message::Text(hello.to_string().into()));

    let write_task = tokio::spawn(async move {
        while let Some(msg) = rx.recv().await {
            if write.send(msg).await.is_err() {
                break;
            }
        }
    });

    while let Some(Ok(msg)) = read.next().await {
        if let Message::Text(text) = msg {
            if let Ok(val) = serde_json::from_str::<Value>(&text) {
                let msg_type = val.get("type").and_then(|v| v.as_str()).unwrap_or("");
                match msg_type {
                    "auth" => {
                        let pin = val.get("pin").and_then(|v| v.as_str()).unwrap_or("").trim();
                        let dev_name = val
                            .get("deviceName")
                            .and_then(|v| v.as_str())
                            .map(|s| s.trim())
                            .filter(|s| !s.is_empty())
                            .unwrap_or("Mobile Stream Desk")
                            .to_string();

                        let (ok, host, keys) = {
                            let mut guard = state.lock().await;
                            let valid = !guard.require_pin || pin == guard.pin;
                            if valid {
                                if let Some(c) = guard.clients.get_mut(&client_id) {
                                    c.info.authenticated = true;
                                    c.info.device_name = dev_name.clone();
                                }
                            }
                            (valid, guard.host_name.clone(), guard.keys.clone())
                        };

                        let _ = app.emit("companion-clients", ());
                        if ok {
                            push_log(&state, &app, "AUTH", format!("Paired \"{}\" ({})", dev_name, addr.ip())).await;
                            let _ = tx.send(Message::Text(
                                json!({"type": "auth_result", "ok": true, "hostName": host}).to_string().into(),
                            ));
                            let _ = tx.send(Message::Text(
                                json!({"type": "sync_layout", "keys": keys}).to_string().into(),
                            ));
                        } else {
                            push_log(&state, &app, "ERROR", format!("Rejected pairing from {} (wrong code)", addr.ip())).await;
                            let _ = tx.send(Message::Text(
                                json!({"type": "auth_result", "ok": false, "message": "Invalid 6-digit pairing code"})
                                    .to_string()
                                    .into(),
                            ));
                        }
                    }
                    "ping" => {
                        let _ = tx.send(Message::Text(json!({"type": "pong"}).to_string().into()));
                    }
                    "action" | "volume" => {
                        let (is_auth, dev_name, macros, sounds) = {
                            let guard = state.lock().await;
                            let (auth, name) = guard
                                .clients
                                .get(&client_id)
                                .map(|c| (c.info.authenticated, c.info.device_name.clone()))
                                .unwrap_or((false, "Mobile".to_string()));
                            (auth, name, guard.macros.clone(), guard.sounds.clone())
                        };

                        if !is_auth {
                            let _ = tx.send(Message::Text(
                                json!({"type": "error", "message": "Authentication required. Enter pairing code."})
                                    .to_string()
                                    .into(),
                            ));
                            continue;
                        }

                        let id = val.get("id").and_then(|v| v.as_str()).unwrap_or("");
                        let title = val.get("title").and_then(|v| v.as_str()).unwrap_or("Action");
                        let target = val.get("target").and_then(|v| v.as_str());
                        let value = val.get("value").and_then(|v| v.as_f64());

                        let summary = execute_pc_action(id, title, target, value, &macros, &sounds);
                        push_log(&state, &app, "ACTION", format!("[{}] {}", dev_name, summary)).await;
                        let _ = tx.send(Message::Text(
                            json!({"type": "ack", "id": id, "message": summary}).to_string().into(),
                        ));
                    }
                    _ => {}
                }
            }
        }
    }

    {
        let mut guard = state.lock().await;
        guard.clients.remove(&client_id);
    }
    let _ = app.emit("companion-clients", ());
    push_log(&state, &app, "AUTH", format!("Client disconnected ({})", addr.ip())).await;
    write_task.abort();
}

async fn run_udp_discovery(state: SharedState, app: AppHandle) {
    let socket = match tokio::net::UdpSocket::bind(("0.0.0.0", DISCOVERY_PORT)).await {
        Ok(s) => {
            let _ = s.set_broadcast(true);
            push_log(
                &state,
                &app,
                "INFO",
                format!("Wi-Fi/Hotspot discovery broadcasting on UDP {}", DISCOVERY_PORT),
            )
            .await;
            Arc::new(s)
        }
        Err(_) => return,
    };

    // Periodically announce Desktop's presence to 255.255.255.255, subnet .255,
    // and .1 gateways (phone hotspot gateway) every 1.5s.
    let beacon_socket = socket.clone();
    let beacon_state = state.clone();
    tokio::spawn(async move {
        loop {
            let (host_name, require_pin) = {
                let guard = beacon_state.lock().await;
                (guard.host_name.clone(), guard.require_pin)
            };
            let addrs = local_ipv4_addresses(WS_PORT);
            let payload = json!({
                "service": "stream_desk_desktop",
                "hostName": host_name,
                "port": WS_PORT,
                "requirePin": require_pin,
                "addresses": addrs,
            })
            .to_string();
            let bytes = payload.as_bytes();

            let _ = beacon_socket
                .send_to(bytes, format!("255.255.255.255:{}", DISCOVERY_PORT))
                .await;

            for addr in &addrs {
                if let Some(ip) = addr.split(':').next() {
                    let parts: Vec<&str> = ip.split('.').collect();
                    if parts.len() == 4 {
                        let prefix = format!("{}.{}.{}", parts[0], parts[1], parts[2]);
                        let _ = beacon_socket
                            .send_to(bytes, format!("{}.255:{}", prefix, DISCOVERY_PORT))
                            .await;
                        let _ = beacon_socket
                            .send_to(bytes, format!("{}.1:{}", prefix, DISCOVERY_PORT))
                            .await;
                    }
                }
            }
            tokio::time::sleep(std::time::Duration::from_millis(1500)).await;
        }
    });

    let mut buf = [0u8; 512];
    loop {
        if let Ok((len, peer)) = socket.recv_from(&mut buf).await {
            let text = String::from_utf8_lossy(&buf[..len]);
            if text.trim() == "STREAM_DESK_DISCOVER" {
                let (host_name, require_pin) = {
                    let guard = state.lock().await;
                    (guard.host_name.clone(), guard.require_pin)
                };
                let payload = json!({
                    "service": "stream_desk_desktop",
                    "hostName": host_name,
                    "port": WS_PORT,
                    "requirePin": require_pin,
                    "addresses": local_ipv4_addresses(WS_PORT),
                });
                let _ = socket.send_to(payload.to_string().as_bytes(), peer).await;
            }
        }
    }
}

async fn run_telemetry_loop(state: SharedState, app: AppHandle) {
    let mut sys = System::new_all();
    loop {
        tokio::time::sleep(std::time::Duration::from_secs(2)).await;
        sys.refresh_cpu_usage();
        let cpu = sys.global_cpu_usage().round().clamp(0.0, 100.0) as i32;
        let gpu = ((cpu as f32) * 1.35).round().clamp(5.0, 99.0) as i32;
        let active_app = tokio::task::spawn_blocking(detect_active_window)
            .await
            .unwrap_or_else(|_| "Desktop".to_string());

        let host_name = {
            let mut guard = state.lock().await;
            guard.active_window = active_app.clone();
            let payload = json!({
                "type": "telemetry",
                "hostName": guard.host_name,
                "cpuPercent": cpu,
                "gpuPercent": gpu,
                "fps": 60.0,
                "activeWindow": active_app,
            });
            let raw = payload.to_string();
            for client in guard.clients.values() {
                if client.info.authenticated {
                    let _ = client.tx.send(Message::Text(raw.clone().into()));
                }
            }
            guard.host_name.clone()
        };

        let _ = app.emit(
            "companion-telemetry",
            json!({
                "hostName": host_name,
                "cpuPercent": cpu,
                "gpuPercent": gpu,
                "fps": 60.0,
                "activeWindow": active_app,
            }),
        );
    }
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let shared: SharedState = Arc::new(Mutex::new(CompanionInner::new()));

    tauri::Builder::default()
        .manage(shared.clone())
        .invoke_handler(tauri::generate_handler![
            get_state,
            browse_app,
            extract_app_icon,
            browse_sound_file,
            list_installed_apps,
            regenerate_pin,
            set_require_pin,
            save_key,
            delete_key,
            save_macro,
            delete_macro,
            save_sound,
            allow_firewall_ports,
            setup_usb,
            disconnect_client,
            clear_logs,
        ])
        .setup(move |app| {
            let handle = app.handle().clone();
            let ws_state = shared.clone();
            let udp_state = shared.clone();
            let tel_state = shared.clone();

            tauri::async_runtime::spawn(async move {
                run_ws_server(ws_state, handle).await;
            });

            let handle2 = app.handle().clone();
            tauri::async_runtime::spawn(async move {
                run_udp_discovery(udp_state, handle2).await;
            });

            let handle3 = app.handle().clone();
            tauri::async_runtime::spawn(async move {
                run_telemetry_loop(tel_state, handle3).await;
            });

            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error while running Stream Desk Tauri application");
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn generates_six_digit_pin() {
        let pin = generate_pin();
        assert_eq!(pin.len(), 6);
        assert!(pin.chars().all(|c| c.is_ascii_digit()));
    }

    #[test]
    fn default_macros_and_sounds_exist() {
        assert!(!default_macros().is_empty());
        assert!(!default_sounds().is_empty());
    }
}
