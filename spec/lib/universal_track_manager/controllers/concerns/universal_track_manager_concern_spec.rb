require "spec_helper"

describe AbcController, :type => :controller do
  describe "GET index" do
    before(:each) do
      request.remote_addr = '1.2.3.4'
      request.user_agent = 'Fake Browser'
    end

    describe "new visit behavior" do
      it "tracks the visitor and creates a visit" do
        get :index
        last_visit = UniversalTrackManager::Visit.last
        last_visit_id = last_visit.id
        expect(@controller.session[:visit_id]).to eq(last_visit_id)
      end

      it "tracks the visitor and sets the IP address" do
        get :index
        last_visit = UniversalTrackManager::Visit.last

        expect(last_visit.ip_v4_address).to eq('1.2.3.4')
      end

      it "tracks the visitor and doesn't set the IP address if disabled" do
        UniversalTrackManager.configure do |config|
          config.track_ips = false
        end

        get :index
        last_visit = UniversalTrackManager::Visit.last

        expect(last_visit.ip_v4_address).to eq(nil)
      end

      it "tracks the visitor and sets the user agent" do
        get :index
        last_visit = UniversalTrackManager::Visit.last

        browser = last_visit.browser
        expect(browser.name).to eq('Fake Browser')
      end


      it "tracks the visitor and doesn't set the user agent if disabled" do
        UniversalTrackManager.configure do |config|
          config.track_user_agent = false
        end

        get :index
        last_visit = UniversalTrackManager::Visit.last
        browser = last_visit.browser
        expect(browser).to eq(nil)
      end

      it "sets the visit's first_pageload" do
        get :index

        last_visit = UniversalTrackManager::Visit.last
        expect(last_visit.first_pageload).to_not be(nil)
      end

      it "the visit's last_pageload will be nil" do
        get :index
        last_visit = UniversalTrackManager::Visit.last
        expect(last_visit.first_pageload).to_not be(nil)

        expect(last_visit.first_pageload).to eq(last_visit.last_pageload)
      end


      it "should have a count of 1" do
        get :index
        last_visit = UniversalTrackManager::Visit.last
        expect(last_visit.count).to eq(1)
      end
    end

    describe "Google click IDs" do
      def configure_gclid(value: nil, presence: true, columns: "utm_source,gclid")
        UniversalTrackManager.configure do |config|
          config.track_utms = true
          config.campaign_columns = columns
          config.track_gclid_present = presence
          config.track_gclid_value = value unless value.nil?
        end
      end

      def campaign_for(gclid)
        get :index, params: { utm_source: "google", gclid: gclid }
        UniversalTrackManager::Visit.find(session[:visit_id]).campaign
      end

      it "shares campaigns without storing the click ID by default" do
        configure_gclid
        campaign = campaign_for("first")
        expect(campaign.gclid).to be_nil
        expect(campaign.gclid_present).to be(true)
        expect(campaign_for("second")).to eq(campaign)
      end

      it "does not treat a string from the environment as an opt-in" do
        configure_gclid(value: "false")
        expect(campaign_for("click").gclid).to be_nil
      end

      it "stores distinct IDs and reuses a campaign for a returning ID" do
        configure_gclid(value: true)
        first = campaign_for("First-123_A")
        second = campaign_for("Second-456_B")
        expect(first.gclid).to eq("First-123_A")
        expect(second.gclid).to eq("Second-456_B")
        expect(second.gclid_present).to be(true)
        expect(second.sha1).not_to eq(first.sha1)
        expect(campaign_for("First-123_A")).to eq(first)
      end

      it "can store the value independently of presence tracking" do
        configure_gclid(value: true, presence: false)
        campaign = campaign_for("click")
        expect(campaign.gclid).to eq("click")
        expect(campaign.gclid_present).to be(false)
      end

      it "still respects the campaign column list when value tracking is enabled" do
        configure_gclid(value: true, columns: "utm_source")
        campaign = campaign_for("click")
        expect(campaign.gclid).to be_nil
        expect(campaign.gclid_present).to be(false)
      end

      it "does not reuse a v0.8.0 campaign keyed by a discarded ID" do
        configure_gclid(value: true)
        key = @controller.gen_campaign_key("utm_source" => "google", "gclid" => "click")
        previous = UniversalTrackManager::Campaign.create!(utm_source: "google", sha1: key, gclid_present: true)
        expect(campaign_for("click").gclid).to eq("click")
        expect(previous.reload.gclid).to be_nil
      end
    end

    describe "existing visit behavior" do
      describe "the ip address" do

        before(:each) do
          request.remote_addr = '1.2.3.4'
        end

        it "should re-attach an existing visit if the IP matches" do
          #1st attempt
          get :index
          first_visit = UniversalTrackManager::Visit.last


          #2nd attempt
          get :index
          last_visit = UniversalTrackManager::Visit.last

          expect(last_visit).to eq(first_visit)
        end

        it "should evict an existing visit if the IP address does not match" do
          get :index
          first_visit = UniversalTrackManager::Visit.last

          request.remote_addr = '5.6.7.8'

          #2nd attempt
          get :index
          last_visit = UniversalTrackManager::Visit.last
          expect(last_visit).to_not eq(first_visit)

        end

        it "should give the second visit the genesis of the first visit" do
          get :index
          first_visit = UniversalTrackManager::Visit.last

          request.remote_addr = '5.6.7.8'

          #2nd attempt
          get :index
          last_visit = UniversalTrackManager::Visit.last
          expect(last_visit.original_visit_id).to eq(first_visit.id)
        end

        it "should give the third visit the genesis of the second visit" do
          get :index
          first_visit = UniversalTrackManager::Visit.last

          request.remote_addr = '5.6.7.8'

          #2nd attempt
          get :index
          second_visit = UniversalTrackManager::Visit.last


          #3rd attempt
          get :index
          last_visit = UniversalTrackManager::Visit.last

          expect(second_visit.original_visit_id).to eq(first_visit.id)
          expect(last_visit.original_visit_id).to eq(first_visit.id) # TODO FIX ME

        end

        it "give the first visit a count of 1 and the second visit a count of 2" do
          get :index
          first_visit = UniversalTrackManager::Visit.last

          request.remote_addr = '5.6.7.8'

          #2nd attempt
          get :index
          second_visit = UniversalTrackManager::Visit.last

          request.remote_addr = '9.10.11.12'

          #3rd attempt
          get :index
          third_visit = UniversalTrackManager::Visit.last

          expect(first_visit.count).to eq(1)
          expect(second_visit.count).to eq(2)

          # expect(third_visit.count).to eq(3) # TODO FIX ME

        end
      end

      describe "the user agent" do
        before(:each) do
          request.user_agent = 'Fake Browser 1'
        end


        it "should re-attach the existing visit if the user agent matches" do
          #1st attempt
          get :index
          first_visit = UniversalTrackManager::Visit.last


          #2nd attempt
          get :index
          last_visit = UniversalTrackManager::Visit.last

          expect(last_visit).to eq(first_visit)
        end

        it "should evict the existing visit if the user agent does not match" do
          #1st attempt
          get :index
          first_visit = UniversalTrackManager::Visit.last

          request.user_agent = 'Fake Browser 2'

          #2nd attempt
          get :index
          last_visit = UniversalTrackManager::Visit.last

          expect(last_visit).to_not eq(first_visit)
        end
      end

      describe "the UTM parameters" do
        it "does NOT track any UTMs if disabled" do
          UniversalTrackManager.configure do |config|
            config.track_utms = false
          end


          get :index, params: {utm_campaign: "abc",
                               utm_medium: "def",
                               utm_source: "ghi",
                               utm_term: "jkl",
                               utm_content: "mno"}


          last_visit = UniversalTrackManager::Visit.last

          campaign = last_visit.campaign

          expect(campaign).to eq(nil)
        end


        it "tracks the visitor and picks up any UTMs if passed" do
          get :index, params: {utm_campaign: "abc",
                               utm_medium: "def",
                               utm_source: "ghi",
                               utm_term: "jkl",
                               utm_content: "mno"}


          last_visit = UniversalTrackManager::Visit.last

          campaign = last_visit.campaign

          expect(campaign.utm_campaign).to eq("abc")
          expect(campaign.utm_medium).to eq("def")
          expect(campaign.utm_source).to eq("ghi")
          expect(campaign.utm_term).to eq("jkl")
          expect(campaign.utm_content).to eq("mno")
        end



        it "should keep the existing visit if the UTM parameters match the first visit" do

          get :index, params: {utm_campaign: "abc",
                               utm_medium: "def",
                               utm_source: "ghi",
                               utm_term: "jkl",
                               utm_content: "mno"}

          first_visit = UniversalTrackManager::Visit.last


          get :index, params: {utm_campaign: "abc",
                               utm_medium: "def",
                               utm_source: "ghi",
                               utm_term: "jkl",
                               utm_content: "mno"}



          second_visit = UniversalTrackManager::Visit.last

          expect(first_visit).to eq(second_visit)
        end

        it "should evict the visit if there are any new UTM parameters" do
          get :index, params: {utm_campaign: "abc",
                               utm_medium: "def",
                               utm_source: "ghi",
                               utm_term: "jkl",
                               utm_content: "mno"}

          first_visit = UniversalTrackManager::Visit.last


          get :index, params: {utm_campaign: "XXX",
                               utm_medium: "YYY",
                               utm_source: "ghi",
                               utm_term: "jkl",
                               utm_content: "mno"}

          second_visit = UniversalTrackManager::Visit.last

          expect(first_visit).to_not eq(second_visit)
        end

        it "should maintain the old visit when no new parameters are passed" do
          get :index, params: {utm_campaign: "abc",
                               utm_medium: "def",
                               utm_source: "ghi",
                               utm_term: "jkl",
                               utm_content: "mno"}

          first_visit = UniversalTrackManager::Visit.last

          get :index
          second_visit = UniversalTrackManager::Visit.last

          expect(first_visit).to eq(second_visit)
        end

      end

      # it "sets the visit's first_pageload" do
      #   get :index
      #   sleep 1.1
      #
      #   get :index
      #
      #   last_visit = UniversalTrackManager::Visit.last
      #   expect(last_visit.first_pageload).to_not be(nil)
      #   expect(last_visit.last_pageload).to_not be(nil)
      # end
      #
      # it "the visit's last_pageload will not be null and will not be the first page loads" do
      #   get :index
      #
      #   sleep 1.1
      #
      #   get :index
      #
      #   last_visit = UniversalTrackManager::Visit.last
      #   expect(last_visit.first_pageload).to_not be(nil)
      #   expect(last_visit.last_pageload).to_not be(nil)
      #   expect(last_visit.last_pageload).to_not eq(last_visit.first_pageload)
      #
      # end
    end
  end
end
