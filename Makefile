export TARGET := iphone:clang:latest:16.0
export ARCHS = arm64 arm64e
export THEOS_PACKAGE_SCHEME = rootless
export INSTALL_TARGET_PROCESSES = WeChat

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = WeChatPlus
WeChatPlus_FILES = Tweak.m Core/WeChatConfig.m Hooks/GroupPat/GroupPatHooks.m Hooks/WeChatPlusSettings/WeChatPlusSettingsViewController.m Hooks/WeChatPlusSettings/WeChatPlusMainViewController.m Hooks/SpiderMan/SpiderManHooks.m Hooks/SpiderMan/MJRenderer.m Hooks/SpiderMan/SpiderManSettingsViewController.m Hooks/RedPacket/RedPacketHooks.m Hooks/RedPacket/RedPacketSettingsViewController.m Hooks/RedPacket/RedPacketGroupPickerViewController.m Hooks/CommonFeatures/CommonFeaturesViewController.m Hooks/CommonFeatures/AnonymousAtSettingsViewController.m Hooks/CommonFeatures/AnonymousAtHooks.m WCPluginsAdapter.m
WeChatPlus_CFLAGS = -fobjc-arc
WeChatPlus_FRAMEWORKS = Foundation UIKit AVFoundation CoreImage Metal MetalKit QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk

BUNDLE_NAME = WeChatPlusPrefs
WeChatPlusPrefs_FILES = WeChatPlusPrefs.m
WeChatPlusPrefs_INSTALL_PATH = /Library/PreferenceBundles
WeChatPlusPrefs_FRAMEWORKS = UIKit

include $(THEOS_MAKE_PATH)/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/WeChatPlusPrefs.plist$(ECHO_END)
