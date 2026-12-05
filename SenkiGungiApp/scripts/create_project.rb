require 'xcodeproj'
root = File.expand_path('..', __dir__)
workspace = File.expand_path('..', root)
project = Xcodeproj::Project.new(File.join(root, 'SenkiGungiApp.xcodeproj'))
app = project.new_target(:application, 'SenkiGungiApp', :ios, '17.0')
group = project.main_group.new_group('Sources')
(Dir[File.join(root, 'App', '*.swift')] + Dir[File.join(workspace, 'SenkiGungiCore', 'Sources', 'SenkiGungiCore', '*.swift')]).sort.each do |path|
  app.source_build_phase.add_file_reference(group.new_file(path))
end
resources = project.main_group.new_group('Resources')
jsons = [
  File.join(workspace, 'outputs', 'senki_gungi', 'CPU_OPPONENTS.json'),
  File.join(workspace, 'outputs', 'senki_gungi', 'game_design', 'CHARACTER_DIALOGUE.json'),
  File.join(workspace, 'outputs', 'senki_gungi', 'game_design', 'TACTICAL_DIALOGUE.json')
]
images = Dir[File.join(root, 'App', 'Resources', 'Characters', '*.png')]
(jsons + images).sort.each { |path| app.resources_build_phase.add_file_reference(resources.new_file(path)) }
asset_catalog = File.join(root, 'App', 'Resources', 'Assets.xcassets')
app.resources_build_phase.add_file_reference(resources.new_file(asset_catalog))
app.build_configurations.each do |c|
  c.build_settings.merge!({
    'SWIFT_VERSION' => '5.0', 'PRODUCT_BUNDLE_IDENTIFIER' => 'com.takeo.SenkiGungi',
    'INFOPLIST_FILE' => 'App/Info.plist', 'TARGETED_DEVICE_FAMILY' => '1',
    'IPHONEOS_DEPLOYMENT_TARGET' => '17.0', 'DEVELOPMENT_TEAM' => 'JS3245KG7Q',
    'CODE_SIGN_STYLE' => 'Automatic', 'MARKETING_VERSION' => '0.1.0', 'CURRENT_PROJECT_VERSION' => '1',
    'ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS' => 'NO',
    'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon'
  })
end
project.save
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app); scheme.set_launch_target(app)
scheme.save_as(project.path, 'SenkiGungiApp', true)
