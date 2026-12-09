require "jekyll-standard-site/tasks"

desc "Refresh the cached link preview metadata in _data/url_metadata.yml"
task :metadata do
  sh "bundle exec jekyll build --config _config.yml,_config_metadata.yml"
end
