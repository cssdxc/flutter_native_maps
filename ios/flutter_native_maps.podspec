Pod::Spec.new do |s|
  s.name = 'flutter_native_maps'
  s.version = '0.1.0-dev.1'
  s.summary = 'Native MapKit views for Flutter Native Maps.'
  s.homepage = 'https://github.com/cssdxc/flutter_native_maps'
  s.license = { :type => 'MIT', :file => '../LICENSE' }
  s.author = 'Flutter Native Maps contributors'
  s.source = { :path => '.' }
  s.source_files = 'flutter_native_maps/Sources/flutter_native_maps/**/*.swift'
  s.resource_bundles = { 'flutter_native_maps_privacy' => ['flutter_native_maps/Sources/flutter_native_maps/PrivacyInfo.xcprivacy'] }
  s.dependency 'Flutter'
  s.framework = 'MapKit'
  s.platform = :ios, '15.0'
  s.swift_version = '5.9'
end
