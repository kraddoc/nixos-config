{ config, pkgs, ... }:

{
  programs.freetube.settings = {
    backendFallback = true;
    barColor = true;
    baseTheme = "everforestDarkHard";
    blurThumbnails = false;
    checkForUpdates = false;
    defaultAutoplayInterruptionIntervalHours = 3;
    defaultQuality = "1440";
    defaultViewingMode = "theatre";
    displayVideoPlayButton = false;
    enableScreenshot = true;
    enableSearchSuggestions = false;
    expandSideBar = false;
    externalPlayer = "mpv";
    hideActiveSubscriptions = false;
    hideChannelCommunity = true;
    hideChannelCourses = false;
    hideChannelHome = false;
    hideChannelReleases = false;
    hideChannelSubscriptions = true;
    hideCommentPhotos = true;
    hideFeaturedChannels = true;
    hideHeaderLogo = false;
    hideLabelsSideBar = true;
    hideLiveChat = true;
    hideLiveStreams = true;
    hidePlaylists = false;
    hidePopularVideos = true;
    hideSearchBar = false;
    hideSharingActions = false;
    hideSubscriptionsCommunity = true;
    hideSubscriptionsShorts = true;
    hideSubscriptionsVideos = false;
    hideToTrayOnMinimize = true;
    hideTrendingVideos = true;
    hideUnsubscribeButton = false;
    hideUpcomingPremieres = true;
    hideUploader = false;
    hideVideoViews = true;
    mainColor = "EverforestDarkGreen";
    onlyShowLatestFromChannel = false;
    screenshotAskPath = false;
    screenshotFilenamePattern = "%Y%M%D-%H%N%S %i";
    screenshotFolderPath = "/home/nergal/pictures/screenshots/freetube";
    secColor = "EverforestDarkGreen";
    settingsSectionSortEnabled = false;
    showDistractionFreeTitles = true;
    showFamilyFriendlyOnly = false;
    sponsorBlockFiller = {
      color = "EverforestDarkPurple";
      skip = "showInSeekBar";
    };
    sponsorBlockInteraction = {
      color = "EverforestDarkOrange";
      skip = "autoSkip";
    };
    sponsorBlockIntro = {
      color = "EverforestDarkBlue";
      skip = "showInSeekBar";
    };
    sponsorBlockMusicOffTopic = {
      color = "EverforestDarkAqua";
      skip = "showInSeekBar";
    };
    sponsorBlockOutro = {
      color = "EverforestDarkBlue";
      skip = "showInSeekBar";
    };
    sponsorBlockRecap = {
      color = "EverforestDarkRed";
      skip = "showInSeekBar";
    };
    sponsorBlockSelfPromo = {
      color = "EverforestDarkYellow";
      skip = "autoSkip";
    };
    sponsorBlockSponsor = {
      color = "EverforestDarkGreen";
      skip = "autoSkip";
    };
    useDeArrowThumbnails = false;
    useDeArrowTitles = true;
    useProxy = false;
    useRssFeeds = true;
    useSponsorBlock = true;
    watchedProgressSavingMode = "semi-auto";
  };
}
