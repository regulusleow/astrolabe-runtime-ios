//
//  ASTRuntimeBootstrap.m
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/7/28.
//

#import <Foundation/Foundation.h>
#import <TargetConditionals.h>

#if TARGET_OS_IOS || TARGET_OS_OSX
extern void AstrolabeRuntimeInstallAutomaticBootstrap(void);

@interface ASTRuntimeBootstrap : NSObject
@end

@implementation ASTRuntimeBootstrap

+ (void)load {
    AstrolabeRuntimeInstallAutomaticBootstrap();
}

@end
#endif
