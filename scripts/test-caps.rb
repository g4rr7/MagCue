require 'tmpdir'
Dir.mktmpdir do |dir|
 ENV['AGENT_BEACON_HOME']=dir
 ENV['AGENT_BEACON_SIMULATE']='1'
 require_relative '../Beacon/bin/caps-lock'
 raise unless Beacon.caps_command('working',0)=='1' && Beacon.caps_command('attention',0.3)=='0'
 config={'enabled'=>true,'rules'=>{'working'=>{'effect'=>'on'},'attention'=>{'effect'=>'blink','hz'=>2.5},'done'=>{'effect'=>'off'},'idle'=>{'effect'=>'system'}}}
 write=lambda do
  File.write(File.join(dir,'new'),JSON.generate(config))
  File.rename(File.join(dir,'new'),File.join(dir,'maghue-caps.json'))
 end
 write.call
 raise unless Beacon.caps_command('idle',0)=='r'
 raise unless Beacon.caps_command('working',0)=='1'
 raise unless Beacon.caps_command('done',0)=='0'
 [0.5,1,1.5,2,2.5].each do |hz|
  config['rules']['attention']['hz']=hz
  write.call
  raise unless Beacon.caps_command('attention',0.25/hz)=='1' && Beacon.caps_command('attention',0.75/hz)=='0'
 end
 config.merge!('testStart'=>Time.now.to_f,'testMode'=>'working')
 write.call
 raise unless Beacon.caps_command('done',0)=='1'
 config['testStart']-=6
 write.call
 raise unless Beacon.caps_command('done',0)=='0'
 config['enabled']=false
 write.call
 raise unless Beacon.caps_command('working',0)=='r'
 puts 'PASS defaults, all effects, five rates, preview expiry and restore'
end
