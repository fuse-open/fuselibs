import sys
STOPS = '<GradientStop Offset="0" Color="#f43f5e"/><GradientStop Offset="0.5" Color="#facc15"/><GradientStop Offset="1" Color="#3b82f6"/>'
MESH = '<MeshGradient Columns="3">' + ''.join('<MeshPoint Color="%s"/>' % c for c in ['#f43f5e','#fb923c','#facc15','#a855f7','#ec4899','#f97316','#3b82f6','#06b6d4','#22c55e']) + '</MeshGradient>'

def cycle(target, low, high, freq):
    return '<WhileTrue Value="true"><Cycle Target="%s" Low="%s" High="%s" Frequency="%s"/></WhileTrue>' % (target, low, high, freq)

def cells(i, s):
    k = s / 64.0
    f = int(round(20 * k))
    lo, hi = int(round(40 * k)), int(round(70 * k))
    return {
        'base_move': '<Rectangle Width="%d" Height="%d" Color="#3b82f6" Alignment="Center"><Translation ux:Name="t%d"/>%s</Rectangle>' % (s, s, i, cycle('t%d.X' % i, -10, 10, 0.5)),
        'surface_resize': '<Rectangle ux:Name="r%d" Height="%d" Width="%d" Color="#3b82f6" CornerRadius="10" Alignment="Center">%s</Rectangle>' % (i, s, lo, cycle('r%d.Width' % i, lo, hi, 0.5)),
        'trim': '<Circle Width="%d" Height="%d" Alignment="Center"><Stroke ux:Name="s%d" Width="6" Color="#22c55e" LineCap="Round" TrimEnd="0.1"/>%s</Circle>' % (s, s, i, cycle('s%d.TrimEnd' % i, 0.1, 1, 0.5)),
        'dash': '<Rectangle Width="%d" Height="%d" CornerRadius="12" Alignment="Center"><Stroke ux:Name="s%d" Width="3" Color="#ef4444" DashLength="6"/>%s</Rectangle>' % (s, s, i, cycle('s%d.DashOffset' % i, 0, 12, 1)),
        'stroke_width': '<Rectangle Width="%d" Height="%d" CornerRadius="12" Alignment="Center" Color="#fff"><Stroke ux:Name="s%d" Width="2" Color="#ef4444"/>%s</Rectangle>' % (s, s, i, cycle('s%d.Width' % i, 1, 8, 0.5)),
        'edges': '<Rectangle Width="%d" Height="%d" Alignment="Center" Color="#fff"><Stroke ux:Name="s%d" Edges="TopAndBottom" Width="2" Color="#6a1b9a"/>%s</Rectangle>' % (s, s, i, cycle('s%d.Width' % i, 1, 8, 0.5)),
        'linear': '<Rectangle Width="%d" Height="%d" Alignment="Center"><LinearGradient ux:Name="g%d">%s</LinearGradient>%s</Rectangle>' % (s, s, i, STOPS, cycle('g%d.Angle' % i, 0, 6.28, 0.5)),
        'radial': '<Circle Width="%d" Height="%d" Alignment="Center"><RadialGradient ux:Name="g%d">%s</RadialGradient>%s</Circle>' % (s, s, i, STOPS, cycle('g%d.EndRadius' % i, 0.3, 0.8, 0.5)),
        'angular': '<Circle Width="%d" Height="%d" Alignment="Center"><AngularGradient ux:Name="g%d">%s</AngularGradient>%s</Circle>' % (s, s, i, STOPS, cycle('g%d.StartAngle' % i, 0, 6.28, 0.5)),
        'mesh_resize': '<Rectangle ux:Name="r%d" Height="%d" Width="%d" CornerRadius="10" Alignment="Center">%s%s</Rectangle>' % (i, s, lo, MESH, cycle('r%d.Width' % i, lo, hi, 0.5)),
        'squircle_resize': '<Rectangle ux:Name="r%d" Height="%d" Width="%d" CornerRadius="20" CornerSmoothing="0.6" Color="#3b82f6" Alignment="Center">%s</Rectangle>' % (i, s, lo, cycle('r%d.Width' % i, lo, hi, 0.5)),
        'text_plain': '<Text ux:Name="x%d" Value="Perf" FontSize="%d" Alignment="Center">%s</Text>' % (i, f, cycle('x%d.FontSize' % i, f - 2, f + 4, 0.5)),
        'text_outline': '<Text ux:Name="x%d" Value="Perf" FontSize="%d" StrokeColor="#111" Alignment="Center">%s</Text>' % (i, f, cycle('x%d.StrokeWidth' % i, 0.5, 3, 0.5)),
    }

modes = ['base_move','surface_resize','trim','dash','stroke_width','edges','linear','radial','angular','mesh_resize','squircle_resize','text_plain','text_outline']
profiles = [('', 24, 64, 4, 6), ('_big', 6, 170, 2, 3), ('_huge', 24, 300, 4, 6)]
import os
names = [m + p[0] for p in profiles for m in modes]
if os.environ.get('SCENES'):
    names = os.environ['SCENES'].split(',')
out = ['<App Background="#222"><ClientPanel ux:Name="Host"><ModeSwitcher Modes="%s"/>' % ','.join(names)]
for suffix, count, size, columns, rows in profiles:
    for m in modes:
        out.append('<Grid ux:Template="%s%s" ColumnCount="%d" RowCount="%d" Background="#1b1b1b">' % (m, suffix, columns, rows))
        for i in range(count):
            out.append('<Panel Background="#e8e8e8" Margin="2">%s</Panel>' % cells(i, size)[m])
        out.append('</Grid>')
out.append('</ClientPanel></App>')
open('MainView.ux', 'w').write('\n'.join(out) + '\n')
print(len(names), 'scenes')
