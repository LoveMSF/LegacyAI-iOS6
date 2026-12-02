export ARCHS = armv7
export TARGET = iphone:clang:10.3:6.0

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = AIChat
AIChat_FILES = main.m AppDelegate.m ChatViewController.m SettingsViewController.m ModelListViewController.m APIClient.m
AIChat_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore
AIChat_CFLAGS = -fobjc-arc
AIChat_LDFLAGS = -Wl,-undefined,dynamic_lookup

include $(THEOS_MAKE_PATH)/application.mk
