#import <Foundation/Foundation.h>
#include <unistd.h>

// Use fixed argv lists so the CLI and Finder take the same launch path.
int main(int argc, char **argv) {
    @autoreleasepool {
        NSBundle *bundle = NSBundle.mainBundle;
        NSURL *bin = [bundle.bundleURL URLByAppendingPathComponent:@"Contents/MacOS"];
        const char *engine = [bin URLByAppendingPathComponent:@"Godot"].fileSystemRepresentation;
        const char *runtime = [bundle.resourceURL URLByAppendingPathComponent:@"runtime"].fileSystemRepresentation;
        const char *node = [bin URLByAppendingPathComponent:@"node"].fileSystemRepresentation;
        const char *path = getenv("PATH");
        NSString *search = [NSString stringWithFormat:@"%@:%s:/opt/homebrew/bin:/usr/local/bin",
                            bin.path, path ?: "/usr/bin:/bin:/usr/sbin:/sbin"];
        setenv("PATH", search.fileSystemRepresentation, 1);
        NSArray *flags = NSProcessInfo.processInfo.arguments;
        if ([flags containsObject:@"--check"]) {
            execl(engine, engine, "--path", runtime, "--headless", "--quit-after", "240",
                  "-s", "study.gd", "--", "--perspective", "--lod", "auto", "--blue", "--check", NULL);
        } else {
            BOOL demo = [flags containsObject:@"--demo"];
            BOOL audit = [flags containsObject:@"--orca-check"];
            execl(engine, engine, "--path", runtime, "--rendering-method", "mobile",
                  "--rendering-driver", "metal", "--audio-driver", "Dummy", "--resolution", "136x180",
                  "-s", "study.gd", "--", "--perspective", "--lod", "auto", "--blue",
                  "--ssao", "--overlay", "--async-hit", "--projects",
                  demo ? "--classroom-demo" : "--orca-node", demo ? NULL : node,
                  audit ? "--orca-check" : NULL, NULL);
        }
        perror("Cannot launch Godot");
        return 1;
    }
}
