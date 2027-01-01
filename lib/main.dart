import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const SensorsApp());

class SensorsApp extends StatelessWidget {
  const SensorsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sensors',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
      home: const SettingsPage(),
    );
  }
}

/// Talks to the Android side (MainActivity.kt), which stores the settings
/// and refreshes the home-screen widget.
const _channel = MethodChannel('sensors/settings');

const _refreshOptions = <int, String>{
  15: '15 minutes',
  30: '30 minutes',
  60: '1 hour',
  120: '2 hours',
  180: '3 hours',
  360: '6 hours',
  720: '12 hours',
  1440: '24 hours',
};

const _palette = <Color>[
  Color(0xFF263238),
  Color(0xFF000000),
  Color(0xFF37474F),
  Color(0xFF1565C0),
  Color(0xFF00695C),
  Color(0xFF2E7D32),
  Color(0xFF6A1B9A),
  Color(0xFFC62828),
  Color(0xFFEF6C00),
  Color(0xFFFFF8E1),
  Color(0xFFFFFFFF),
];

const _textPalette = <Color>[
  Color(0xFFFFFFFF),
  Color(0xFFE0E0E0),
  Color(0xFF000000),
  Color(0xFF424242),
  Color(0xFFFFEB3B),
  Color(0xFFFFB300),
  Color(0xFF4DD0E1),
  Color(0xFFAED581),
  Color(0xFFFF8A65),
  Color(0xFF1565C0),
];

/// Time format values, as stored on the Android side.
const _timeFormats = <String, String>{
  'system': 'Phone setting',
  '24h': '24 h',
  '12h': '12 h AM/PM',
};

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _pmId = TextEditingController();
  final _tempId = TextEditingController();

  /// The temperature ID follows the pollution ID (+1) until the user types one.
  bool _tempFollowsPm = true;

  /// The temperature ID shown was filled in by the app: ask the user to check it.
  bool _tempGuessed = false;

  bool _loaded = false;
  bool _openedFromWidget = false;
  bool _showTimestamp = true;
  bool _showTemperature = true;
  bool _showPm25 = true;
  bool _showPm10 = true;
  bool _showHumidity = false;
  bool _showPressure = false;
  bool _showSeaLevelPressure = false;
  int _refreshMinutes = 60;
  bool _transparent = true;
  Color _color = _palette.first;
  double _opacity = 0.8;
  bool _textAuto = true;
  Color _textColor = _textPalette.first;
  String _timeFormat = 'system';

  @override
  void initState() {
    super.initState();
    // Sent by MainActivity when it is reopened while already running.
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'reload') await _load();
    });
    _load();
  }

  @override
  void dispose() {
    _pmId.dispose();
    _tempId.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final m = await _channel.invokeMapMethod<String, dynamic>('load') ?? {};
    final fromWidget = await _channel.invokeMethod<bool>('openedFromWidget') ?? false;
    final argb = (m['backgroundColor'] as int? ?? 0xCC263238) & 0xFFFFFFFF;
    setState(() {
      _pmId.text = m['pmSensorId'] as String? ?? '';
      _tempId.text = m['tempSensorId'] as String? ?? '';
      _tempFollowsPm = _tempId.text.isEmpty || _tempId.text == _guessedTempId;
      _tempGuessed = false;
      if (_tempId.text.isEmpty) _guessTempId();
      _showTimestamp = m['showTimestamp'] as bool? ?? true;
      _showTemperature = m['showTemperature'] as bool? ?? true;
      _showPm25 = m['showPm25'] as bool? ?? true;
      _showPm10 = m['showPm10'] as bool? ?? true;
      _showHumidity = m['showHumidity'] as bool? ?? false;
      _showPressure = m['showPressure'] as bool? ?? false;
      _showSeaLevelPressure = m['showSeaLevelPressure'] as bool? ?? false;
      final minutes = m['refreshMinutes'] as int? ?? 60;
      _refreshMinutes = _refreshOptions.containsKey(minutes) ? minutes : 60;
      _transparent = m['transparent'] as bool? ?? true;
      _color = Color(argb | 0xFF000000);
      _opacity = ((argb >> 24) & 0xFF) / 255;
      _textAuto = m['textColorAuto'] as bool? ?? true;
      _textColor = Color(((m['textColor'] as int? ?? 0xFFFFFFFF) & 0xFFFFFFFF) | 0xFF000000);
      final format = m['timeFormat'] as String? ?? 'system';
      _timeFormat = _timeFormats.containsKey(format) ? format : 'system';
      _openedFromWidget = fromWidget;
      _loaded = true;
    });
  }

  /// Stations usually register both sensors together, with consecutive IDs.
  String get _guessedTempId {
    final pm = int.tryParse(_pmId.text);
    return pm == null ? '' : '${pm + 1}';
  }

  void _guessTempId() {
    _tempId.text = _guessedTempId;
    _tempGuessed = _tempId.text.isNotEmpty;
  }

  bool get _needsTemp =>
      _showTemperature || _showHumidity || _showPressure || _showSeaLevelPressure;

  int get _backgroundArgb => ((_opacity * 255).round() << 24) | (_color.toARGB32() & 0x00FFFFFF);

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await _channel.invokeMethod('save', {
      'pmSensorId': _pmId.text.trim(),
      // Don't read a guessed sensor when none of its values are shown.
      'tempSensorId': _tempGuessed && !_needsTemp ? '' : _tempId.text.trim(),
      'showTimestamp': _showTimestamp,
      'showTemperature': _showTemperature,
      'showPm25': _showPm25,
      'showPm10': _showPm10,
      'showHumidity': _showHumidity,
      'showPressure': _showPressure,
      'showSeaLevelPressure': _showSeaLevelPressure,
      'refreshMinutes': _refreshMinutes,
      'transparent': _transparent,
      'backgroundColor': _backgroundArgb,
      'textColorAuto': _textAuto,
      'textColor': _textColor.toARGB32(),
      'timeFormat': _timeFormat,
    });
    if (!mounted) return;
    if (_openedFromWidget) {
      // Back to the home screen, where the widget is now refreshing.
      SystemNavigator.pop();
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Saved. The widget is refreshing.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final theme = Theme.of(context);
    final needsPm = _showPm25 || _showPm10;

    return Scaffold(
      appBar: AppBar(title: const Text('Sensor widget settings')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            if (!_openedFromWidget)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.widgets_outlined),
                  title: const Text('Add the widget to your home screen'),
                  subtitle: const Text(
                    'Long-press the home screen → Widgets → Sensors. '
                    'On the widget, tap to refresh and tap ⚙ to come back here.',
                  ),
                ),
              ),
            _Section('Sensors'),
            TextFormField(
              controller: _pmId,
              decoration: const InputDecoration(
                labelText: 'Pollution sensor ID (PM2.5 / PM10)',
                hintText: 'e.g. 84388',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) =>
                  needsPm && (v == null || v.trim().isEmpty) ? 'Needed to show PM values' : null,
              onChanged: (_) {
                if (_tempFollowsPm) setState(_guessTempId);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _tempId,
              decoration: const InputDecoration(
                labelText: 'Temperature sensor ID',
                hintText: 'e.g. 84389',
                helperText: 'Also gives humidity and pressure, if the sensor measures them',
                helperMaxLines: 2,
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) => _needsTemp && (v == null || v.trim().isEmpty)
                  ? 'Needed to show temperature, humidity or pressure'
                  : null,
              onChanged: (v) => setState(() {
                _tempFollowsPm = v.isEmpty;
                _tempGuessed = false;
              }),
            ),
            if (_tempGuessed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber, size: 20, color: theme.colorScheme.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Please check this ID. It is only a guess (pollution sensor ID + 1) '
                        'and may belong to another station.',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Sensor IDs are shown on the map at maps.sensor.community '
                '(click your station; each sensor has its own ID).',
                style: theme.textTheme.bodySmall,
              ),
            ),
            _Section('Values to show'),
            SwitchListTile(
              title: const Text('Measurement time'),
              value: _showTimestamp,
              onChanged: (v) => setState(() => _showTimestamp = v),
            ),
            if (_showTimestamp)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SegmentedButton<String>(
                  segments: [
                    for (final e in _timeFormats.entries)
                      ButtonSegment(value: e.key, label: Text(e.value)),
                  ],
                  selected: {_timeFormat},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _timeFormat = s.first),
                ),
              ),
            SwitchListTile(
              title: const Text('PM2.5'),
              value: _showPm25,
              onChanged: (v) => setState(() => _showPm25 = v),
            ),
            SwitchListTile(
              title: const Text('PM10'),
              value: _showPm10,
              onChanged: (v) => setState(() => _showPm10 = v),
            ),
            SwitchListTile(
              title: const Text('Temperature'),
              subtitle: const Text('Shown as "Temp"'),
              value: _showTemperature,
              onChanged: (v) => setState(() => _showTemperature = v),
            ),
            SwitchListTile(
              title: const Text('Relative humidity'),
              subtitle: const Text('Shown as "Hum". Sensors: BME280, DHT22, SHT3x…'),
              value: _showHumidity,
              onChanged: (v) => setState(() => _showHumidity = v),
            ),
            SwitchListTile(
              title: const Text('Pressure'),
              subtitle: const Text('Shown as "Pres". Sensors: BME280, BMP280'),
              value: _showPressure,
              onChanged: (v) => setState(() => _showPressure = v),
            ),
            SwitchListTile(
              title: const Text('Pressure at sea level'),
              subtitle: const Text('Shown as "SLP". Sensors: BME280, BMP280'),
              value: _showSeaLevelPressure,
              onChanged: (v) => setState(() => _showSeaLevelPressure = v),
            ),
            _Section('Refresh'),
            DropdownButtonFormField<int>(
              initialValue: _refreshMinutes,
              decoration: const InputDecoration(
                labelText: 'Refresh every',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final e in _refreshOptions.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _refreshMinutes = v ?? 60),
            ),
            _Section('Background'),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Transparent')),
                ButtonSegment(value: false, label: Text('Colored')),
              ],
              selected: {_transparent},
              onSelectionChanged: (s) => setState(() => _transparent = s.first),
            ),
            if (!_transparent) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in _palette)
                    _ColorDot(
                      color: c,
                      selected: c.toARGB32() == _color.toARGB32(),
                      onTap: () => setState(() => _color = c),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Opacity'),
                  Expanded(
                    child: Slider(
                      value: _opacity,
                      min: 0.2,
                      max: 1,
                      divisions: 8,
                      label: '${(_opacity * 100).round()}%',
                      onChanged: (v) => setState(() => _opacity = v),
                    ),
                  ),
                ],
              ),
            ],
            _Section('Text color'),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Automatic')),
                ButtonSegment(value: false, label: Text('Custom')),
              ],
              selected: {_textAuto},
              onSelectionChanged: (s) => setState(() => _textAuto = s.first),
            ),
            if (_textAuto)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'White or black, whichever contrasts with the background.',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in _textPalette)
                    _ColorDot(
                      color: c,
                      selected: c.toARGB32() == _textColor.toARGB32(),
                      onTap: () => setState(() => _textColor = c),
                    ),
                ],
              ),
            ],
            _Section('Preview'),
            _WidgetPreview(
              background: _transparent ? Colors.transparent : Color(_backgroundArgb),
              textColor: _textAuto ? null : _textColor,
              use24h: switch (_timeFormat) {
                '24h' => true,
                '12h' => false,
                _ => MediaQuery.alwaysUse24HourFormatOf(context),
              },
              showTimestamp: _showTimestamp,
              showTemperature: _showTemperature,
              showPm25: _showPm25,
              showPm10: _showPm10,
              showHumidity: _showHumidity,
              showPressure: _showPressure,
              showSeaLevelPressure: _showSeaLevelPressure,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _save,
        icon: const Icon(Icons.check),
        label: const Text('Save'),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.selected, required this.onTap});
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 3 : 1,
          ),
        ),
      ),
    );
  }
}

/// Approximates the home-screen widget, drawn over a wallpaper-like gradient
/// so transparency is visible.
class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({
    required this.background,
    required this.textColor,
    required this.use24h,
    required this.showTimestamp,
    required this.showTemperature,
    required this.showPm25,
    required this.showPm10,
    required this.showHumidity,
    required this.showPressure,
    required this.showSeaLevelPressure,
  });

  final Color background;

  /// Null = automatic (contrast with the background).
  final Color? textColor;
  final bool use24h;
  final bool showTimestamp, showTemperature, showPm25, showPm10;
  final bool showHumidity, showPressure, showSeaLevelPressure;

  @override
  Widget build(BuildContext context) {
    final lightBg = background.a > 0.4 && background.computeLuminance() > 0.5;
    final fg = textColor ?? (lightBg ? Colors.black87 : Colors.white);
    final shadow = [const Shadow(color: Color(0x66000000), blurRadius: 3, offset: Offset(0, 1))];

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 1, bottom: 1, right: 20), // room for the gear
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              label,
              style: TextStyle(color: fg.withValues(alpha: 0.8), fontSize: 13, shadows: shadow),
            ),
          ),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 15,
                fontWeight: FontWeight.bold,
                shadows: shadow,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          colors: [Color(0xFF5C6BC0), Color(0xFF26A69A), Color(0xFFFFB74D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Container(
          width: 220,
          decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showPm25) row('PM2.5', '4 µg/m³'),
                    if (showPm10) row('PM10', '8 µg/m³'),
                    if (showTemperature) row('Temp', '21 °C'),
                    if (showHumidity) row('Hum', '62 %'),
                    if (showPressure) row('Pres', '1005 hPa'),
                    if (showSeaLevelPressure) row('SLP', '1013 hPa'),
                    if (showTimestamp)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          use24h ? '14:44' : '2:44 PM',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: fg.withValues(alpha: 0.85),
                            fontSize: 11,
                            shadows: shadow,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                top: 9,
                right: 9,
                child: Icon(Icons.settings, size: 18, color: fg.withValues(alpha: 0.7)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
