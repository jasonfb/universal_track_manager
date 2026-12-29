
require 'spec_helper.rb'
require 'generators/universal_track_manager/install_generator'
require 'tmpdir'



describe UniversalTrackManager do
  it "keeps gclid in the generated column list without enabling value tracking" do
    Dir.mktmpdir do |dir|
      UniversalTrackManager::InstallGenerator.start(["--add=gclid", "--quiet"], destination_root: dir)
      load File.join(dir, "config/initializers/universal_track_manager.rb")
      expect(UniversalTrackManager.campaign_column_symbols).to include(:utm_source, :gclid)
      expect(UniversalTrackManager.track_gclid_value?).to be(false)
    end
  end

  context("#configure") do
    it "should be able to be configured" do
      UniversalTrackManager.configure do |config|
        config.track_ips = false
        config.track_utms = false
        config.track_user_agent = false
      end
    end

    it "should be able to turn track_ips off" do
      UniversalTrackManager.configure do |config|
        config.track_ips = false
      end
      expect(UniversalTrackManager.track_ips?).to be(false)
    end

    it "should be able to turn track_utms off" do
      UniversalTrackManager.configure do |config|
        config.track_utms = false
      end
      expect(UniversalTrackManager.track_utms?).to be(false)
    end

    it "should be able to turn track_user_agent off" do
      UniversalTrackManager.configure do |config|
        config.track_user_agent = false
      end
      expect(UniversalTrackManager.track_user_agent?).to be(false)
    end

    it "should be able to turn track_http_referrer off" do
      UniversalTrackManager.configure do |config|
        config.track_http_referrer = false
      end
      expect(UniversalTrackManager.track_http_referrer?).to be(false)
    end
  end
end
