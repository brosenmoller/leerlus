# Builds windows/runner/resources/app_icon.ico from assets/icons/leerlus_icon_transparent.png.
#
# flutter_launcher_icons only writes a single 256px entry, which Windows then
# downscales poorly for the taskbar (16-48px). This crops the artwork to its
# bounds, pads it to a square with a thin margin, and embeds every standard
# size, each resampled with high-quality bicubic filtering.
#
# Run from the repo root:  pwsh tool/generate_windows_icon.ps1

param(
    [string]$Source = "assets/icons/leerlus_icon_transparent.png",
    [string]$Output = "windows/runner/resources/app_icon.ico",
    [double]$Margin = 0.04
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
# Touch GDI+ once so every assembly it is split across is loaded, then
# reference them all; the exact set differs between .NET versions.
$null = New-Object System.Drawing.Bitmap 1, 1
$refs = [AppDomain]::CurrentDomain.GetAssemblies() |
    Where-Object { -not $_.IsDynamic -and $_.Location } |
    ForEach-Object Location

Add-Type -ReferencedAssemblies $refs -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class IconBuilder {
    // Bounding box of pixels with meaningful alpha.
    static Rectangle ContentBounds(Bitmap bmp) {
        var data = bmp.LockBits(new Rectangle(0, 0, bmp.Width, bmp.Height),
            ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        var px = new byte[data.Stride * bmp.Height];
        Marshal.Copy(data.Scan0, px, 0, px.Length);
        bmp.UnlockBits(data);
        int x0 = bmp.Width, y0 = bmp.Height, x1 = -1, y1 = -1;
        for (int y = 0; y < bmp.Height; y++)
            for (int x = 0; x < bmp.Width; x++)
                if (px[y * data.Stride + x * 4 + 3] > 8) {
                    if (x < x0) x0 = x; if (x > x1) x1 = x;
                    if (y < y0) y0 = y; if (y > y1) y1 = y;
                }
        if (x1 < 0) throw new Exception("Source image is fully transparent.");
        return Rectangle.FromLTRB(x0, y0, x1 + 1, y1 + 1);
    }

    static byte[] RenderPng(Bitmap src, Rectangle content, int size, double margin) {
        using (var dst = new Bitmap(size, size, PixelFormat.Format32bppArgb))
        using (var g = Graphics.FromImage(dst)) {
            g.Clear(Color.Transparent);
            g.CompositingMode = CompositingMode.SourceOver;
            g.CompositingQuality = CompositingQuality.HighQuality;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.SmoothingMode = SmoothingMode.HighQuality;

            double avail = size * (1 - 2 * margin);
            double scale = avail / Math.Max(content.Width, content.Height);
            float w = (float)(content.Width * scale), h = (float)(content.Height * scale);
            var target = new RectangleF((size - w) / 2f, (size - h) / 2f, w, h);
            using (var attrs = new ImageAttributes()) {
                attrs.SetWrapMode(WrapMode.TileFlipXY); // no dark fringe at the edges
                g.DrawImage(src, Rectangle.Round(target), content.X, content.Y,
                    content.Width, content.Height, GraphicsUnit.Pixel, attrs);
            }
            using (var ms = new MemoryStream()) {
                dst.Save(ms, ImageFormat.Png);
                return ms.ToArray();
            }
        }
    }

    public static void Build(string source, string output, double margin, int[] sizes) {
        using (var src = new Bitmap(source)) {
            var content = ContentBounds(src);
            var images = new byte[sizes.Length][];
            for (int i = 0; i < sizes.Length; i++)
                images[i] = RenderPng(src, content, sizes[i], margin);

            using (var fs = File.Create(output))
            using (var bw = new BinaryWriter(fs)) {
                bw.Write((short)0); bw.Write((short)1); bw.Write((short)sizes.Length);
                int offset = 6 + 16 * sizes.Length;
                for (int i = 0; i < sizes.Length; i++) {
                    byte dim = (byte)(sizes[i] >= 256 ? 0 : sizes[i]);
                    bw.Write(dim); bw.Write(dim); bw.Write((byte)0); bw.Write((byte)0);
                    bw.Write((short)1); bw.Write((short)32);
                    bw.Write(images[i].Length); bw.Write(offset);
                    offset += images[i].Length;
                }
                foreach (var img in images) bw.Write(img);
            }
        }
    }
}
"@

$root = Split-Path -Parent $PSScriptRoot
$src = Join-Path $root $Source
$out = Join-Path $root $Output
[IconBuilder]::Build($src, $out, $Margin, [int[]](16, 20, 24, 32, 40, 48, 64, 96, 128, 256))
Write-Host "Wrote $Output"
