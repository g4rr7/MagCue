# Run the bundled MagHue controller with a configurable Caps Lock policy.
# Its locking, event collection, output.json, keyboard backlight and HID helper stay intact.
require_relative 'agent-beacon'

module MagHueCaps
  def caps_command(mode, elapsed)
    path = File.join(runtime, 'maghue-caps.json')
    return super unless File.file?(path)
    stat = File.stat(path)
    stamp = [stat.ino, stat.mtime]
    if @caps_stamp != stamp
      config = JSON.parse(File.read(path, 16_384))
      return super unless config.is_a?(Hash)
      @caps_config, @caps_stamp = config, stamp
    end
    cfg = @caps_config
    return 'r' unless cfg.fetch('enabled', true)
    start = cfg['testStart']
    if start.is_a?(Numeric)
      delta = Time.now.to_f - start
      if delta >= 0 && delta < 5
        elapsed = delta
        mode = cfg['testMode']
      end
    end
    rule = cfg.fetch('rules').fetch(mode)
    case rule.fetch('effect')
    when 'on' then '1'
    when 'off' then '0'
    when 'system' then 'r'
    when 'blink'
      hz = Float(rule.fetch('hz')).clamp(0.5, 2.5)
      (elapsed * hz) % 1.0 < 0.5 ? '1' : '0'
    else super
    end
  rescue SystemCallError, JSON::ParserError, KeyError, TypeError, ArgumentError, NoMethodError
    super
  end
end

Beacon.singleton_class.prepend(MagHueCaps)
if $PROGRAM_NAME == __FILE__
  FileUtils.mkdir_p(Beacon.runtime,mode:0700)
  File.write(File.join(Beacon.runtime,'maghue-controller.pid'),Process.pid.to_s,perm:0600)
  Beacon.main(['run'])
end
