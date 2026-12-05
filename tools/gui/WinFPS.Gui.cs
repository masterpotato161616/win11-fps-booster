using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Reflection;
using System.Text;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace WinFPS
{
    static class Program
    {
        public const string Version = "1.12.0";
        public const string Author = "Masterpotato";
        public static string ScriptPath;
        public static string DataDir;
        public static Image BgImage;

        [STAThread]
        static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            try
            {
                ScriptPath = ExtractScript();
                DataDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "WinFPS");
                if (!Directory.Exists(DataDir)) Directory.CreateDirectory(DataDir);
                try
                {
                    Assembly asm = Assembly.GetExecutingAssembly();
                    foreach (string n in asm.GetManifestResourceNames())
                    {
                        if (n.EndsWith("bg.png", StringComparison.OrdinalIgnoreCase))
                        {
                            using (Stream s = asm.GetManifestResourceStream(n))
                            {
                                if (s != null) BgImage = Image.FromStream(s);
                            }
                            break;
                        }
                    }
                }
                catch { }
            }
            catch (Exception ex)
            {
                MessageBox.Show("无法展开内置脚本：" + ex.Message, "WinFPS", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return;
            }
            Application.Run(new MainForm());
        }

        static string ExtractScript()
        {
            Assembly asm = Assembly.GetExecutingAssembly();
            string res = null;
            foreach (string n in asm.GetManifestResourceNames())
                if (n.EndsWith("WinFPS.ps1", StringComparison.OrdinalIgnoreCase)) { res = n; break; }
            if (res == null) throw new Exception("缺少脚本资源");

            byte[] data;
            using (Stream s = asm.GetManifestResourceStream(res))
            using (MemoryStream ms = new MemoryStream())
            {
                s.CopyTo(ms);
                data = ms.ToArray();
            }
            string dir = Path.Combine(Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location), "WinFPS-engine");
            Directory.CreateDirectory(dir);
            string p = Path.Combine(dir, "WinFPS.ps1");
            if (!File.Exists(p) || new FileInfo(p).Length != data.Length) File.WriteAllBytes(p, data);
            return p;
        }
    }

    public static class Theme
    {
        public static readonly Color Bg = Color.FromArgb(13, 17, 23);
        public static readonly Color Panel = Color.FromArgb(22, 27, 34);
        public static readonly Color Card = Color.FromArgb(28, 33, 40);
        public static readonly Color Line = Color.FromArgb(48, 54, 61);
        public static readonly Color Text = Color.FromArgb(201, 209, 217);
        public static readonly Color Dim = Color.FromArgb(139, 148, 158);
        public static readonly Color Accent = Color.FromArgb(63, 185, 80);
        public static readonly Color Blue = Color.FromArgb(88, 166, 255);
        public static readonly Color Red = Color.FromArgb(248, 81, 73);
        public static readonly Color Warn = Color.FromArgb(210, 153, 34);

        public static Font H1 = new Font("Microsoft YaHei UI", 22f, FontStyle.Bold);
        public static Font Body = new Font("Microsoft YaHei UI", 9f);
        public static Font Bold9 = new Font("Microsoft YaHei UI", 9f, FontStyle.Bold);
        public static Font Mono = new Font("Consolas", 9.5f);
    }

    public class FlatButton : Button
    {
        bool hover;
        public Color AccentColor = Theme.Blue;

        public FlatButton()
        {
            FlatStyle = FlatStyle.Flat;
            FlatAppearance.BorderSize = 0;
            BackColor = Theme.Card;
            ForeColor = Theme.Text;
            Font = Theme.Body;
            Cursor = Cursors.Hand;
            Height = 38;
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer, true);
        }

        protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { hover = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e) { hover = false; Invalidate(); base.OnMouseDown(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
            using (GraphicsPath path = Round(r, 6))
            {
                Color fill = Enabled ? (hover ? Blend(Theme.Card, AccentColor, 0.2f) : Theme.Card) : Color.FromArgb(23, 27, 33);
                using (SolidBrush b = new SolidBrush(fill)) g.FillPath(b, path);
                using (Pen p = new Pen((hover && Enabled) ? AccentColor : Theme.Line, 1f)) g.DrawPath(p, path);
                using (SolidBrush bar = new SolidBrush(Enabled ? AccentColor : Theme.Line))
                    g.FillRectangle(bar, 9, Height / 2 - 7, 3, 14);
            }
            TextRenderer.DrawText(g, Text, Font, new Rectangle(20, 0, Width - 24, Height),
                Enabled ? Theme.Text : Theme.Dim, TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis);
        }

        static Color Blend(Color a, Color b, float t)
        {
            return Color.FromArgb(
                (int)(a.R + (b.R - a.R) * t),
                (int)(a.G + (b.G - a.G) * t),
                (int)(a.B + (b.B - a.B) * t));
        }

        public static GraphicsPath Round(Rectangle r, int radius)
        {
            GraphicsPath p = new GraphicsPath();
            int d = radius * 2;
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }
    }

    public class CardPanel : Panel
    {
        public CardPanel()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer, true);
            BackColor = Theme.Bg;
        }
        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
            using (GraphicsPath p = FlatButton.Round(r, 8))
            {
                using (SolidBrush b = new SolidBrush(Theme.Panel)) e.Graphics.FillPath(b, p);
                using (Pen pen = new Pen(Theme.Line, 1f)) e.Graphics.DrawPath(pen, p);
            }
            base.OnPaint(e);
        }
    }

    public class AdvancedForm : Form
    {
        public string ResultArgs;
        CheckedListBox list;
        TextBox gamePath;

        public AdvancedForm()
        {
            Text = "高级选项";
            Size = new Size(620, 420);
            StartPosition = FormStartPosition.CenterParent;
            BackColor = Theme.Panel;
            ForeColor = Theme.Text;
            Font = Theme.Body;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false; MinimizeBox = false;

            Label hint = new Label();
            hint.Text = "这些选项有真实取舍，不是越优化越好。勾选后才会执行。";
            hint.ForeColor = Theme.Dim;
            hint.SetBounds(18, 14, 560, 22);
            Controls.Add(hint);

            list = new CheckedListBox();
            list.BackColor = Theme.Bg;
            list.ForeColor = Theme.Text;
            list.BorderStyle = BorderStyle.FixedSingle;
            list.Font = Theme.Body;
            list.CheckOnClick = true;
            list.SetBounds(18, 44, 568, 190);
            list.Items.Add(new ListItem("pagefile", "固定虚拟内存        收益 ★★    占硬盘，32G 以上没必要"));
            list.Items.Add(new ListItem("sysmain", "关闭 SysMain 预读    收益 ★     纯 SSD 机型基本无收益"));
            list.Items.Add(new ListItem("hvci", "关闭内存完整性      收益 ★★★★  降低内核防护，需重启"));
            list.Items.Add(new ListItem("vbs", "关闭 VBS            收益 ★★★★  连带关掉 WSL2 / Docker / 沙盒"));
            list.Items.Add(new ListItem("fsopt", "关闭某个游戏的全屏优化  收益 ★★  需要指定游戏 exe"));
            Controls.Add(list);

            Label gp = new Label();
            gp.Text = "游戏 exe（只在勾选最后一项时用到）";
            gp.ForeColor = Theme.Dim;
            gp.SetBounds(18, 246, 300, 20);
            Controls.Add(gp);

            gamePath = new TextBox();
            gamePath.BackColor = Theme.Bg;
            gamePath.ForeColor = Theme.Text;
            gamePath.BorderStyle = BorderStyle.FixedSingle;
            gamePath.SetBounds(18, 268, 470, 24);
            Controls.Add(gamePath);

            Button browse = new Button();
            browse.Text = "浏览…";
            browse.FlatStyle = FlatStyle.Flat;
            browse.FlatAppearance.BorderColor = Theme.Line;
            browse.BackColor = Theme.Card;
            browse.ForeColor = Theme.Text;
            browse.SetBounds(496, 267, 90, 26);
            browse.Click += BrowseClick;
            Controls.Add(browse);

            Button ok = new Button();
            ok.Text = "执行选中的项";
            ok.FlatStyle = FlatStyle.Flat;
            ok.FlatAppearance.BorderColor = Theme.Accent;
            ok.BackColor = Theme.Card;
            ok.ForeColor = Theme.Accent;
            ok.SetBounds(360, 320, 110, 32);
            ok.Click += OkClick;
            Controls.Add(ok);

            Button cancel = new Button();
            cancel.Text = "取消";
            cancel.FlatStyle = FlatStyle.Flat;
            cancel.FlatAppearance.BorderColor = Theme.Line;
            cancel.BackColor = Theme.Card;
            cancel.ForeColor = Theme.Dim;
            cancel.SetBounds(476, 320, 110, 32);
            cancel.Click += delegate { DialogResult = DialogResult.Cancel; Close(); };
            Controls.Add(cancel);
        }

        void BrowseClick(object sender, EventArgs e)
        {
            OpenFileDialog d = new OpenFileDialog();
            d.Filter = "可执行文件|*.exe";
            if (d.ShowDialog() == DialogResult.OK) gamePath.Text = d.FileName;
        }

        void OkClick(object sender, EventArgs e)
        {
            List<string> ids = new List<string>();
            foreach (object o in list.CheckedItems) ids.Add(((ListItem)o).Id);
            if (ids.Count == 0) { MessageBox.Show("一项都没选。"); return; }
            if (ids.Contains("fsopt") && gamePath.Text.Trim().Length == 0)
            {
                MessageBox.Show("勾选了「关闭某个游戏的全屏优化」，但没有指定游戏 exe。");
                return;
            }
            string args = "-Mode aaa -Advanced -Yes -Only " + string.Join(",", ids.ToArray()) + " -NoColor";
            if (ids.Contains("fsopt")) args += " -GamePath \"" + gamePath.Text.Trim() + "\"";
            ResultArgs = args;
            DialogResult = DialogResult.OK;
            Close();
        }

        class ListItem
        {
            public string Id;
            string text;
            public ListItem(string id, string t) { Id = id; text = t; }
            public override string ToString() { return text; }
        }
    }

    public class MainForm : Form
    {
        RichTextBox output;
        Label status;
        ProgressBar bar;
        Panel hwPanel;
        List<FlatButton> buttons = new List<FlatButton>();
        Process running;

        public MainForm()
        {
            AutoScaleMode = AutoScaleMode.None;
            if (Program.BgImage != null)
            {
                BackgroundImage = Program.BgImage;
                BackgroundImageLayout = ImageLayout.Stretch;
            }
            Text = "WinFPS  ·  v" + Program.Version;
            Size = new Size(1180, 820);
            MinimumSize = new Size(960, 620);
            StartPosition = FormStartPosition.CenterScreen;
            BackColor = Theme.Bg;
            ForeColor = Theme.Text;
            Font = Theme.Body;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            BuildLayout();
            LoadHardware();
        }



        void BuildLayout()
        {
            Panel body = new Panel();
            body.Dock = DockStyle.Fill;
            body.Padding = new Padding(22, 12, 22, 6);
            body.BackColor = Color.Transparent;
            Controls.Add(body);

            Panel left = new Panel();
            left.Dock = DockStyle.Left;
            left.Width = 348;
            left.BackColor = Color.Transparent;

            CardPanel right = new CardPanel();
            right.Dock = DockStyle.Fill;
            right.Padding = new Padding(14, 12, 8, 12);
            body.Controls.Add(right);
            body.Controls.Add(left);

            output = new RichTextBox();
            output.Dock = DockStyle.Fill;
            output.BackColor = Theme.Bg;
            output.ForeColor = Theme.Text;
            output.Font = Theme.Mono;
            output.BorderStyle = BorderStyle.None;
            output.ReadOnly = true;
            output.WordWrap = false;
            output.DetectUrls = false;
            output.ScrollBars = RichTextBoxScrollBars.Vertical;
            right.Controls.Add(output);

            Label tip = new Label();
            tip.Text = "所有改动都写备份，随时能还原。";
            tip.ForeColor = Theme.Dim;
            tip.Dock = DockStyle.Bottom;
            tip.Height = 30;
            left.Controls.Add(tip);

            string[,] defs = new string[,] {
                { "体检",         "check" },
                { "网游优化",     "net" },
                { "3A 优化",      "aaa" },
                { "全量优化",     "all" },
                { "高级选项",     "advanced" },
                { "一键还原",     "revert" },
                { "清理内存",     "ram" },
                { "清理 C 盘",    "disk" },
                { "开启更新",     "update-enable" },
                { "禁用更新",     "update-disable" },
                { "查看日志",     "logs" },
                { "日志目录",     "openlogs" }
            };
            int idx = 0;
            for (int row = 0; row < 6; row++)
            {
                for (int col = 0; col < 2; col++)
                {
                    if (idx >= defs.GetLength(0)) break;
                    FlatButton b = new FlatButton();
                    b.Text = defs[idx, 0];
                    b.Tag = defs[idx, 1];
                    b.SetBounds(col * 170, row * 50, 162, 38);
                    b.Click += OnAction;
                    string tag = defs[idx, 1];
                    if (tag == "update-enable") b.AccentColor = Theme.Accent;
                    else if (tag == "update-disable") b.AccentColor = Theme.Warn;
                    else if (tag == "revert") b.AccentColor = Theme.Red;
                    left.Controls.Add(b);
                    buttons.Add(b);
                    idx++;
                }
            }

            Panel footer = new Panel();
            footer.Dock = DockStyle.Bottom;
            footer.Height = 36;
            footer.BackColor = Color.Transparent;
            Controls.Add(footer);

            status = new Label();
            status.Text = "就绪";
            status.ForeColor = Theme.Dim;
            status.AutoSize = true;
            status.Location = new Point(28, 9);
            footer.Controls.Add(status);

            bar = new ProgressBar();
            bar.Style = ProgressBarStyle.Marquee;
            bar.MarqueeAnimationSpeed = 0;
            bar.Size = new Size(180, 3);
            bar.Location = new Point(28, 26);
            bar.Visible = false;
            footer.Controls.Add(bar);

            hwPanel = new CardPanel();
            hwPanel.Dock = DockStyle.Top;
            hwPanel.Height = 154;
            hwPanel.Padding = new Padding(0);
            Controls.Add(hwPanel);

            Panel header = new Panel();
            header.Dock = DockStyle.Top;
            header.Height = 96;
            header.BackColor = Color.Transparent;
            Controls.Add(header);

            Label title = new Label();
            title.Text = "WinFPS";
            title.Font = Theme.H1;
            title.ForeColor = Theme.Blue;
            title.AutoSize = true;
            title.Location = new Point(24, 12);
            header.Controls.Add(title);

            Label ver = new Label();
            ver.Text = "v" + Program.Version;
            ver.ForeColor = Theme.Accent;
            ver.Font = Theme.Bold9;
            ver.AutoSize = true;
            ver.Location = new Point(206, 34);
            header.Controls.Add(ver);

            Label sub = new Label();
            sub.Text = "Windows 10 / 11 游戏优化   ·   逐项可还原   ·   by " + Program.Author;
            sub.ForeColor = Theme.Dim;
            sub.AutoSize = true;
            sub.Location = new Point(28, 64);
            header.Controls.Add(sub);

            Write("WinFPS " + Program.Version + "  ·  选一个功能开始", Theme.Dim);
            Write("", Theme.Text);
        }

        void LoadHardware()
        {
            string json = Path.Combine(Program.DataDir, "sysinfo.json");
            if (!File.Exists(json))
            {
                hwPanel.Controls.Add(MakeLabel("正在读取本机配置…", Theme.Dim, 20, 14));
                RunScript("-Mode sysinfo -NoColor", true, delegate { ReloadHardware(); });
                return;
            }
            ReloadHardware();
        }

        void ReloadHardware()
        {
            if (InvokeRequired) { BeginInvoke(new MethodInvoker(ReloadHardware)); return; }
            hwPanel.Controls.Clear();
            try
            {
                string text = File.ReadAllText(Path.Combine(Program.DataDir, "sysinfo.json"), Encoding.UTF8);
                Dictionary<string, object> d = new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(text);

                string cpu = Str(d, "Cpu");
                int cores = Int(d, "Cores"), threads = Int(d, "Threads"), mhz = Int(d, "CpuMax");
                string gpu = Str(d, "Gpu"), drv = Str(d, "Driver");
                double vram = Num(d, "Vram");
                int ram = Int(d, "Ram"), ramSpeed = Int(d, "RamSpeed"), slots = Int(d, "Slots"), sticks = Int(d, "Sticks");
                string ramType = Str(d, "RamType");

                StringBuilder disk = new StringBuilder();
                object disksObj = null;
                System.Collections.IEnumerable diskEnum = null;
                if (d.TryGetValue("Disks", out disksObj)) { diskEnum = disksObj as System.Collections.IEnumerable; }
                if (diskEnum != null && !(disksObj is string))
                {
                    foreach (object o in diskEnum)
                    {
                        Dictionary<string, object> dd = o as Dictionary<string, object>;
                        if (dd == null) continue;
                        if (disk.Length > 0) disk.Append("   ·   ");
                        disk.Append(Str(dd, "Model")).Append(" ").Append(Int(dd, "GB")).Append(" GB");
                        string bus = Str(dd, "Bus"), media = Str(dd, "Media");
                        if (bus.Length > 0) disk.Append(" ").Append(bus);
                        if (media.Length > 0) disk.Append(" ").Append(media);
                    }
                }

                string cpuLine = cpu;
                if (cores > 0) cpuLine += "   " + cores + " 核";
                if (threads > 0) cpuLine += " / " + threads + " 线程";
                if (mhz > 0) cpuLine += "   " + (mhz / 1000.0).ToString("0.00") + " GHz";

                string gpuLine = gpu;
                if (vram > 0) gpuLine += "   " + vram + " GB";
                if (drv.Length > 0) gpuLine += "   驱动 " + drv;

                string ramLine = ram + " GB " + ramType + (ramSpeed > 0 ? "-" + ramSpeed : "");
                if (slots > 0) ramLine += "   " + slots + " 槽 / 已插 " + sticks;

                int y = 12;
                Row("机型", Str(d, "Model") + (Str(d, "Bios").Length > 0 ? "     BIOS " + Str(d, "Bios") : ""), ref y);
                Row("主板", Str(d, "Board"), ref y);
                Row("处理器", cpuLine, ref y);
                Row("显卡", gpuLine, ref y);
                Row("内存", ramLine, ref y);
                Row("显示与存储", Str(d, "Screen") + "   ·   " + disk.ToString(), ref y);
            }
            catch (Exception ex)
            {
                hwPanel.Controls.Add(MakeLabel("读取配置失败：" + ex.Message, Theme.Red, 20, 14));
            }
        }

        void Row(string key, string val, ref int y)
        {
            Label a = MakeLabel(key, Theme.Dim, 20, y);
            hwPanel.Controls.Add(a);
            Label b = MakeLabel(val, Theme.Text, 96, y);
            hwPanel.Controls.Add(b);
            y += 22;
        }

        Label MakeLabel(string t, Color c, int x, int y)
        {
            Label l = new Label();
            l.Text = t;
            l.ForeColor = c;
            l.AutoSize = true;
            l.Location = new Point(x, y);
            return l;
        }

        static string Str(Dictionary<string, object> d, string k)
        {
            object o;
            return (d != null && d.TryGetValue(k, out o) && o != null) ? o.ToString() : "";
        }
        static int Int(Dictionary<string, object> d, string k)
        {
            object o; int r;
            if (d != null && d.TryGetValue(k, out o) && o != null && int.TryParse(o.ToString(), out r)) return r;
            return 0;
        }
        static double Num(Dictionary<string, object> d, string k)
        {
            object o; double r;
            if (d != null && d.TryGetValue(k, out o) && o != null && double.TryParse(o.ToString(), out r)) return r;
            return 0;
        }

        void OnAction(object sender, EventArgs e)
        {
            FlatButton b = (FlatButton)sender;
            string tag = (string)b.Tag;

            if (tag == "openlogs")
            {
                string dir = Path.Combine(Program.DataDir, "logs");
                if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
                Process.Start("explorer.exe", dir);
                return;
            }
            if (running != null) { SetStatus("正在执行，请等当前任务结束", Theme.Warn); return; }

            string args = null;
            bool write = true;
            switch (tag)
            {
                case "check": args = "-Mode check -NoColor"; write = false; break;
                case "net": args = "-Mode net -Yes -NoColor"; break;
                case "aaa": args = "-Mode aaa -Yes -NoColor"; break;
                case "all": args = "-Mode all -Yes -NoColor"; break;
                case "revert": args = "-Mode revert -Yes -NoColor"; break;
                case "ram": args = "-Mode ram -Yes -NoColor"; break;
                case "disk": args = "-Mode disk -Yes -NoColor"; break;
                case "update-enable": args = "-Mode update -Enable -Yes -NoColor"; break;
                case "update-disable": args = "-Mode update -Disable -Yes -NoColor"; break;
                case "logs": args = "-Mode logs -NoColor"; write = false; break;
                case "advanced":
                    using (AdvancedForm f = new AdvancedForm())
                    {
                        if (f.ShowDialog(this) != DialogResult.OK) return;
                        args = f.ResultArgs;
                    }
                    break;
            }
            if (args == null) return;

            string prompt = tag == "revert" ? "将把之前的改动全部还原，继续？" : "将修改系统设置，全部会备份、可一键还原。继续？";
            if (write && MessageBox.Show(prompt, "确认", MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return;

            Execute(args);
        }

        void Execute(string psArgs)
        {
            output.Clear();
            Write("$ WinFPS " + psArgs, Theme.Dim);
            Write("", Theme.Text);

            ProcessStartInfo psi = new ProcessStartInfo("powershell.exe",
                "-NoProfile -ExecutionPolicy Bypass -File \"" + Program.ScriptPath + "\" " + psArgs);
            psi.UseShellExecute = false;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            psi.CreateNoWindow = true;
            psi.StandardOutputEncoding = Encoding.UTF8;
            psi.StandardErrorEncoding = Encoding.UTF8;
            psi.WorkingDirectory = Path.GetDirectoryName(Program.ScriptPath);

            running = new Process();
            running.StartInfo = psi;
            running.OutputDataReceived += delegate(object s, DataReceivedEventArgs ev) { if (ev.Data != null) AppendLine(ev.Data); };
            running.ErrorDataReceived += delegate(object s, DataReceivedEventArgs ev) { if (ev.Data != null) AppendLine(ev.Data); };
            running.EnableRaisingEvents = true;
            running.Exited += delegate { try { BeginInvoke(new MethodInvoker(OnFinished)); } catch { } };

            SetRunning(true);
            running.Start();
            running.BeginOutputReadLine();
            running.BeginErrorReadLine();
        }

        void RunScript(string args, bool silent, MethodInvoker done)
        {
            if (running != null) return;
            ProcessStartInfo psi = new ProcessStartInfo("powershell.exe",
                "-NoProfile -ExecutionPolicy Bypass -File \"" + Program.ScriptPath + "\" " + args);
            psi.UseShellExecute = false;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            psi.CreateNoWindow = true;
            psi.StandardOutputEncoding = Encoding.UTF8;
            psi.StandardErrorEncoding = Encoding.UTF8;
            psi.WorkingDirectory = Path.GetDirectoryName(Program.ScriptPath);

            running = new Process();
            running.StartInfo = psi;
            running.OutputDataReceived += delegate(object s, DataReceivedEventArgs ev) { if (!silent && ev.Data != null) AppendLine(ev.Data); };
            running.ErrorDataReceived += delegate(object s, DataReceivedEventArgs ev) { if (!silent && ev.Data != null) AppendLine(ev.Data); };
            running.EnableRaisingEvents = true;
            running.Exited += delegate
            {
                try
                {
                    BeginInvoke(new MethodInvoker(delegate
                    {
                        OnFinished();
                        if (done != null) done();
                    }));
                }
                catch { }
            };
            running.Start();
            running.BeginOutputReadLine();
            running.BeginErrorReadLine();
        }

        void OnFinished()
        {
            int code = -1;
            try { if (running != null) code = running.ExitCode; } catch { }
            try { if (running != null) running.Dispose(); } catch { }
            running = null;
            SetRunning(false);
            if (code == 0) SetStatus("完成", Theme.Accent);
            else SetStatus("结束，退出码 " + code, code < 0 ? Theme.Dim : Theme.Warn);
        }

        void SetRunning(bool on)
        {
            foreach (FlatButton b in buttons) b.Enabled = !on;
            bar.Visible = on;
            bar.MarqueeAnimationSpeed = on ? 40 : 0;
            if (on) SetStatus("执行中…", Theme.Blue);
        }

        void SetStatus(string text, Color color)
        {
            if (InvokeRequired) { BeginInvoke(new MethodInvoker(delegate { SetStatus(text, color); })); return; }
            status.Text = text;
            status.ForeColor = color;
        }

        void AppendLine(string s)
        {
            if (InvokeRequired) { BeginInvoke(new Action<string>(AppendLine), s); return; }
            string t = s.TrimStart();
            Color c = Theme.Text;
            if (t.StartsWith("✔")) c = Theme.Accent;
            else if (t.StartsWith("✖")) c = Theme.Red;
            else if (t.StartsWith("!")) c = Theme.Warn;
            else if (t.StartsWith("·") || t.StartsWith("原理") || t.StartsWith("处理") || t.StartsWith("原因")) c = Theme.Dim;
            else if (t.StartsWith("─")) c = Theme.Line;
            Write(s, c);
        }

        void Write(string s, Color c)
        {
            output.SelectionStart = output.TextLength;
            output.SelectionLength = 0;
            output.SelectionColor = c;
            output.AppendText(s + Environment.NewLine);
            output.SelectionStart = output.TextLength;
            output.ScrollToCaret();
        }
    }
}
