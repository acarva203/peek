namespace Peek;

internal sealed class Reminder : Form
{
    private readonly Label clock;
    protected override bool ShowWithoutActivation => true;

    public Reminder(Icon icon, Action open)
    {
        Text = "Time to Peek!";
        Icon = icon;
        AutoScaleDimensions = new SizeF(96, 96);
        AutoScaleMode = AutoScaleMode.Dpi;
        FormBorderStyle = FormBorderStyle.FixedToolWindow;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.Manual;
        TopMost = true;
        ClientSize = new Size(392, 150);
        BackColor = Color.FromArgb(231, 246, 255);
        ForeColor = Color.FromArgb(22, 31, 45);
        Controls.Add(new PictureBox {
            Image = icon.ToBitmap(), Bounds = new Rectangle(14, 17, 48, 48),
            SizeMode = PictureBoxSizeMode.Zoom, AccessibleName = "Peek"
        });
        Controls.Add(new Label {
            Text = Text, Font = new Font("Segoe UI", 14, FontStyle.Bold),
            Bounds = new Rectangle(72, 10, 220, 32)
        });
        clock = new Label {
            Font = new Font("Segoe UI", 13, FontStyle.Bold),
            TextAlign = ContentAlignment.TopRight, Bounds = new Rectangle(296, 11, 78, 32),
            AccessibleName = "Time remaining"
        };
        Controls.Add(clock);
        Controls.Add(new Label {
            Text = "Your screen and a selfie, in one shot. Late Peeks are welcome too.",
            Bounds = new Rectangle(74, 45, 306, 46), Font = new Font("Segoe UI", 10)
        });
        var dismiss = MakeButton("Dismiss", 129, 104, false);
        var take = MakeButton("Take a Peek", 242, 134, true);
        dismiss.Click += (_, _) => Close();
        take.Click += (_, _) => open();
        AcceptButton = take;
        CancelButton = dismiss;
        Controls.AddRange([dismiss, take]);
        Shown += (_, _) => {
            var area = Screen.FromPoint(Cursor.Position).WorkingArea;
            Location = new Point(Math.Max(area.Left, area.Right - Width - 14), Math.Max(area.Top, area.Bottom - Height - 14));
        };
    }

    private static Button MakeButton(string text, int x, int width, bool primary)
    {
        // Use explicit foreground and background pairs, including hover and pressed states.
        var button = new Button {
            Text = text, Bounds = new Rectangle(x, 98, width, 36), FlatStyle = FlatStyle.Flat,
            Font = new Font("Segoe UI", 10, FontStyle.Bold), UseVisualStyleBackColor = false,
            BackColor = primary ? Color.FromArgb(21, 30, 44) : Color.White,
            ForeColor = primary ? Color.White : Color.FromArgb(21, 30, 44)
        };
        button.FlatAppearance.BorderColor = primary ? button.BackColor : Color.FromArgb(164, 187, 203);
        button.FlatAppearance.MouseOverBackColor = primary ? Color.FromArgb(42, 61, 88) : Color.AliceBlue;
        button.FlatAppearance.MouseDownBackColor = primary ? Color.Black : Color.LightBlue;
        return button;
    }

    public void SetRemaining(int seconds) => clock.Text = $"{seconds / 60}:{seconds % 60:00}";
}
