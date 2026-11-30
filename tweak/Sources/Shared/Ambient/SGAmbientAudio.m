#import "SGAmbientAudio.h"
#import <AVFoundation/AVFoundation.h>

static NSString *const kSGAmbientPlayingKey = @"com.spotifyglass.taurus.ambient.playing";
static NSString *const kSGAmbientSceneIDKey = @"com.spotifyglass.taurus.ambient.sceneID";
static NSString *const kSGAmbientMasterVolKey = @"com.spotifyglass.taurus.ambient.masterVolume";
static NSString *const kSGAmbientSleepTimerKey = @"com.spotifyglass.taurus.ambient.sleepTimerMinutes";
static NSString *const kSGAmbientLevelsDictKey = @"com.spotifyglass.taurus.ambient.soundLevels";

static NSString *const kSGAmbientOptPlayerSwitchKey = @"com.spotifyglass.taurus.ambient.opt.playerSwitch";
static NSString *const kSGAmbientOptHomeCardKey = @"com.spotifyglass.taurus.ambient.opt.homeCard";
static NSString *const kSGAmbientOptLowerMusicKey = @"com.spotifyglass.taurus.ambient.opt.lowerMusic";
static NSString *const kSGAmbientOptPausePodcastsKey = @"com.spotifyglass.taurus.ambient.opt.pausePodcasts";
static NSString *const kSGAmbientOptSleepFadeKey = @"com.spotifyglass.taurus.ambient.opt.sleepFade";

static NSString *const kSGSoundRain = @"rain";
static NSString *const kSGSoundThunder = @"thunder";
static NSString *const kSGSoundFireplace = @"fireplace";
static NSString *const kSGSoundWind = @"wind";
static NSString *const kSGSoundForest = @"forest";
static NSString *const kSGSoundOcean = @"ocean";
static NSString *const kSGSoundCafe = @"cafe";
static NSString *const kSGSoundTrain = @"train";
static NSString *const kSGSoundSoftNoise = @"soft_noise";
static NSString *const kSGSoundBrownNoise = @"brown_noise";
static NSString *const kSGSoundCrickets = @"crickets";
static NSString *const kSGSoundCampfire = @"campfire";

@implementation SGAmbientScenePreset
@end

@interface SGAmbientAudioEngine ()
@property (nonatomic, strong) AVAudioEngine *engine;
@property (nonatomic, strong, nullable) AVAudioSourceNode *sourceNode;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSNumber *> *levels;
@property (nonatomic, strong, nullable) NSTimer *sleepTimer;
@property (nonatomic, assign) NSTimeInterval sleepRemainingSeconds;
@property (nonatomic, assign) double sampleCounter;
@property (nonatomic, assign) uint32_t rngState;
@property (nonatomic, assign) float lpRainL;
@property (nonatomic, assign) float lpRainR;
@property (nonatomic, assign) float lpWindL;
@property (nonatomic, assign) float lpWindR;
@property (nonatomic, assign) float lpOceanL;
@property (nonatomic, assign) float lpOceanR;
@property (nonatomic, assign) float lpCafeL;
@property (nonatomic, assign) float lpCafeR;
@property (nonatomic, assign) float lpTrainL;
@property (nonatomic, assign) float lpTrainR;
@property (nonatomic, assign) float lpBrownL;
@property (nonatomic, assign) float lpBrownR;
@property (nonatomic, assign) float lpSoftL;
@property (nonatomic, assign) float lpSoftR;
@property (nonatomic, assign) float thunderEnv;
@property (nonatomic, assign) double thunderCooldown;
@end

@implementation SGAmbientAudioEngine

+ (instancetype)sharedEngine {
    static SGAmbientAudioEngine *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

+ (NSArray<NSString *> *)allSoundKeys {
    return @[
        kSGSoundRain,
        kSGSoundThunder,
        kSGSoundFireplace,
        kSGSoundWind,
        kSGSoundForest,
        kSGSoundOcean,
        kSGSoundCafe,
        kSGSoundTrain,
        kSGSoundSoftNoise,
        kSGSoundBrownNoise,
        kSGSoundCrickets,
        kSGSoundCampfire
    ];
}

+ (NSString *)displayNameForSoundKey:(NSString *)key {
    static NSDictionary<NSString *, NSString *> *map = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        map = @{
            kSGSoundRain: @"Rain",
            kSGSoundThunder: @"Thunder",
            kSGSoundFireplace: @"Fireplace",
            kSGSoundWind: @"Wind",
            kSGSoundForest: @"Forest",
            kSGSoundOcean: @"Ocean",
            kSGSoundCafe: @"Cafe",
            kSGSoundTrain: @"Train",
            kSGSoundSoftNoise: @"Soft noise",
            kSGSoundBrownNoise: @"Brown noise",
            kSGSoundCrickets: @"Night crickets",
            kSGSoundCampfire: @"Campfire crackle"
        };
    });
    return map[key] ?: key;
}

+ (NSArray<SGAmbientScenePreset *> *)scenePresets {
    static NSArray<SGAmbientScenePreset *> *scenes = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SGAmbientScenePreset *rainy = [SGAmbientScenePreset new];
        rainy.identifier = @"rainy_night";
        rainy.title = @"Rainy night";
        rainy.subtitle = @"Rain on the window, thunder far away";
        rainy.symbolName = @"cloud.moon.rain.fill";
        rainy.soundLevels = @{
            kSGSoundRain: @1.0f,
            kSGSoundThunder: @1.0f,
            kSGSoundFireplace: @0.0f,
            kSGSoundWind: @1.0f,
            kSGSoundForest: @1.0f,
            kSGSoundOcean: @0.05f,
            kSGSoundCafe: @0.0f,
            kSGSoundTrain: @0.0f,
            kSGSoundSoftNoise: @1.0f,
            kSGSoundBrownNoise: @0.25f,
            kSGSoundCrickets: @0.0f,
            kSGSoundCampfire: @0.0f
        };

        SGAmbientScenePreset *fireplace = [SGAmbientScenePreset new];
        fireplace.identifier = @"fireplace";
        fireplace.title = @"Fireplace";
        fireplace.subtitle = @"Warm hearth crackle and gentle room glow";
        fireplace.symbolName = @"flame.fill";
        fireplace.soundLevels = @{
            kSGSoundRain: @0.0f,
            kSGSoundThunder: @0.0f,
            kSGSoundFireplace: @0.85f,
            kSGSoundWind: @0.20f,
            kSGSoundForest: @0.0f,
            kSGSoundOcean: @0.0f,
            kSGSoundCafe: @0.10f,
            kSGSoundTrain: @0.0f,
            kSGSoundSoftNoise: @0.30f,
            kSGSoundBrownNoise: @0.40f,
            kSGSoundCrickets: @0.0f,
            kSGSoundCampfire: @0.75f
        };

        SGAmbientScenePreset *forest = [SGAmbientScenePreset new];
        forest.identifier = @"forest";
        forest.title = @"Forest";
        forest.subtitle = @"Breeze through pines, birds and dusk insects";
        forest.symbolName = @"tree.fill";
        forest.soundLevels = @{
            kSGSoundRain: @0.0f,
            kSGSoundThunder: @0.0f,
            kSGSoundFireplace: @0.0f,
            kSGSoundWind: @0.45f,
            kSGSoundForest: @0.85f,
            kSGSoundOcean: @0.0f,
            kSGSoundCafe: @0.0f,
            kSGSoundTrain: @0.0f,
            kSGSoundSoftNoise: @0.25f,
            kSGSoundBrownNoise: @0.15f,
            kSGSoundCrickets: @0.55f,
            kSGSoundCampfire: @0.0f
        };

        SGAmbientScenePreset *ocean = [SGAmbientScenePreset new];
        ocean.identifier = @"ocean_tide";
        ocean.title = @"Ocean tide";
        ocean.subtitle = @"Rolling waves and deep coastal surf";
        ocean.symbolName = @"water.waves";
        ocean.soundLevels = @{
            kSGSoundRain: @0.0f,
            kSGSoundThunder: @0.0f,
            kSGSoundFireplace: @0.0f,
            kSGSoundWind: @0.40f,
            kSGSoundForest: @0.0f,
            kSGSoundOcean: @0.90f,
            kSGSoundCafe: @0.0f,
            kSGSoundTrain: @0.0f,
            kSGSoundSoftNoise: @0.20f,
            kSGSoundBrownNoise: @0.35f,
            kSGSoundCrickets: @0.0f,
            kSGSoundCampfire: @0.0f
        };

        SGAmbientScenePreset *cafe = [SGAmbientScenePreset new];
        cafe.identifier = @"cozy_cafe";
        cafe.title = @"Cozy cafe";
        cafe.subtitle = @"Soft room murmur, rain outside and warmth";
        cafe.symbolName = @"cup.and.saucer.fill";
        cafe.soundLevels = @{
            kSGSoundRain: @0.30f,
            kSGSoundThunder: @0.0f,
            kSGSoundFireplace: @0.0f,
            kSGSoundWind: @0.0f,
            kSGSoundForest: @0.0f,
            kSGSoundOcean: @0.0f,
            kSGSoundCafe: @0.80f,
            kSGSoundTrain: @0.0f,
            kSGSoundSoftNoise: @0.35f,
            kSGSoundBrownNoise: @0.10f,
            kSGSoundCrickets: @0.0f,
            kSGSoundCampfire: @0.0f
        };

        SGAmbientScenePreset *nightTrain = [SGAmbientScenePreset new];
        nightTrain.identifier = @"night_train";
        nightTrain.title = @"Night train";
        nightTrain.subtitle = @"Steady rail rhythm and distant night air";
        nightTrain.symbolName = @"tram.fill";
        nightTrain.soundLevels = @{
            kSGSoundRain: @0.20f,
            kSGSoundThunder: @0.0f,
            kSGSoundFireplace: @0.0f,
            kSGSoundWind: @0.25f,
            kSGSoundForest: @0.0f,
            kSGSoundOcean: @0.0f,
            kSGSoundCafe: @0.0f,
            kSGSoundTrain: @0.85f,
            kSGSoundSoftNoise: @0.25f,
            kSGSoundBrownNoise: @0.30f,
            kSGSoundCrickets: @0.0f,
            kSGSoundCampfire: @0.0f
        };

        scenes = @[rainy, fireplace, forest, ocean, cafe, nightTrain];
    });
    return scenes;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _engine = [[AVAudioEngine alloc] init];
        _levels = [NSMutableDictionary dictionary];
        _rngState = 0x13579BDFu;
        _masterVolume = 1.0f;
        _activeSceneID = @"rainy_night";
        _showSwitchInPlayer = YES;
        _showHomeCard = NO;
        _lowerDuringLoudMusic = NO;
        _pauseForPodcasts = YES;
        _sleepTimerFade = NO;
        [self refreshFromDefaults];
        [self buildAudioGraphIfNeeded];
    }
    return self;
}

- (float)nextWhiteSample {
    uint32_t x = self.rngState;
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    self.rngState = x;
    return ((float)(x & 0x00FFFFFFu) / 8388607.5f) - 1.0f;
}

- (void)refreshFromDefaults {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];

    NSString *savedScene = [defaults stringForKey:kSGAmbientSceneIDKey];
    if (savedScene.length > 0) {
        _activeSceneID = savedScene;
    }

    if ([defaults objectForKey:kSGAmbientMasterVolKey] != nil) {
        _masterVolume = MAX(0.0f, MIN(1.0f, [defaults floatForKey:kSGAmbientMasterVolKey]));
    } else {
        _masterVolume = 1.0f;
    }

    _sleepTimerMinutes = [defaults integerForKey:kSGAmbientSleepTimerKey];

    NSDictionary *savedLevels = [defaults dictionaryForKey:kSGAmbientLevelsDictKey];
    SGAmbientScenePreset *defaultPreset = [[self class] scenePresets].firstObject;
    [self.levels removeAllObjects];

    for (NSString *key in [[self class] allSoundKeys]) {
        NSNumber *raw = [savedLevels isKindOfClass:[NSDictionary class]] ? savedLevels[key] : nil;
        if ([raw isKindOfClass:[NSNumber class]]) {
            [self.levels setObject:@(MAX(0.0f, MIN(1.0f, raw.floatValue))) forKey:key];
        } else {
            NSNumber *fallback = defaultPreset.soundLevels[key] ?: @0.0f;
            [self.levels setObject:fallback forKey:key];
        }
    }

    if ([defaults objectForKey:kSGAmbientOptPlayerSwitchKey] != nil) {
        _showSwitchInPlayer = [defaults boolForKey:kSGAmbientOptPlayerSwitchKey];
    }
    if ([defaults objectForKey:kSGAmbientOptHomeCardKey] != nil) {
        _showHomeCard = [defaults boolForKey:kSGAmbientOptHomeCardKey];
    }
    if ([defaults objectForKey:kSGAmbientOptLowerMusicKey] != nil) {
        _lowerDuringLoudMusic = [defaults boolForKey:kSGAmbientOptLowerMusicKey];
    }
    if ([defaults objectForKey:kSGAmbientOptPausePodcastsKey] != nil) {
        _pauseForPodcasts = [defaults boolForKey:kSGAmbientOptPausePodcastsKey];
    }
    if ([defaults objectForKey:kSGAmbientOptSleepFadeKey] != nil) {
        _sleepTimerFade = [defaults boolForKey:kSGAmbientOptSleepFadeKey];
    }
}

- (void)persistState {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:self.playing forKey:kSGAmbientPlayingKey];
    [defaults setObject:self.activeSceneID forKey:kSGAmbientSceneIDKey];
    [defaults setFloat:self.masterVolume forKey:kSGAmbientMasterVolKey];
    [defaults setInteger:self.sleepTimerMinutes forKey:kSGAmbientSleepTimerKey];
    [defaults setObject:[self.levels copy] forKey:kSGAmbientLevelsDictKey];

    [defaults setBool:self.showSwitchInPlayer forKey:kSGAmbientOptPlayerSwitchKey];
    [defaults setBool:self.showHomeCard forKey:kSGAmbientOptHomeCardKey];
    [defaults setBool:self.lowerDuringLoudMusic forKey:kSGAmbientOptLowerMusicKey];
    [defaults setBool:self.pauseForPodcasts forKey:kSGAmbientOptPausePodcastsKey];
    [defaults setBool:self.sleepTimerFade forKey:kSGAmbientOptSleepFadeKey];
}

- (float)levelForSoundKey:(NSString *)key {
    NSNumber *val = self.levels[key];
    return val ? MAX(0.0f, MIN(1.0f, val.floatValue)) : 0.0f;
}

- (void)setLevel:(float)level forSoundKey:(NSString *)key {
    if (key.length == 0) return;
    [self.levels setObject:@(MAX(0.0f, MIN(1.0f, level))) forKey:key];
    [self persistState];
}

- (void)applyScenePreset:(SGAmbientScenePreset *)preset autoPlay:(BOOL)autoPlay {
    if (!preset) return;
    self.activeSceneID = preset.identifier;
    for (NSString *key in [[self class] allSoundKeys]) {
        NSNumber *num = preset.soundLevels[key] ?: @0.0f;
        [self.levels setObject:@(MAX(0.0f, MIN(1.0f, num.floatValue))) forKey:key];
    }
    [self persistState];
    if (autoPlay) {
        [self startPlayback];
    }
}

- (void)setSleepTimerMinutes:(NSInteger)sleepTimerMinutes {
    _sleepTimerMinutes = MAX(0, sleepTimerMinutes);
    [[NSUserDefaults standardUserDefaults] setInteger:_sleepTimerMinutes forKey:kSGAmbientSleepTimerKey];
    [self rescheduleSleepTimer];
}

- (void)rescheduleSleepTimer {
    [self.sleepTimer invalidate];
    self.sleepTimer = nil;
    self.sleepRemainingSeconds = 0.0;

    if (!self.playing || self.sleepTimerMinutes <= 0) return;

    self.sleepRemainingSeconds = (NSTimeInterval)self.sleepTimerMinutes * 60.0;
    __weak typeof(self) weakSelf = self;
    self.sleepTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer * _Nonnull timer) {
        #pragma unused(timer)
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.sleepRemainingSeconds -= 1.0;
        if (strongSelf.sleepRemainingSeconds <= 0.0) {
            [strongSelf stopPlayback];
        }
    }];
}

- (void)buildAudioGraphIfNeeded {
    if (self.sourceNode) return;

    AVAudioFormat *format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:44100.0 channels:2];
    __weak typeof(self) weakSelf = self;

    AVAudioSourceNode *node = [[AVAudioSourceNode alloc] initWithFormat:format renderBlock:^OSStatus(BOOL * _Nonnull isSilence, const AudioTimeStamp * _Nonnull timestamp, AVAudioFrameCount frameCount, AudioBufferList * _Nonnull outputData) {
        #pragma unused(timestamp)
        __strong typeof(weakSelf) s = weakSelf;
        if (!s || !s.playing || s.masterVolume <= 0.001f) {
            *isSilence = YES;
            for (UInt32 b = 0; b < outputData->mNumberBuffers; b++) {
                memset(outputData->mBuffers[b].mData, 0, outputData->mBuffers[b].mDataByteSize);
            }
            return noErr;
        }

        double sr = format.sampleRate;
        float lvlRain = [s levelForSoundKey:kSGSoundRain];
        float lvlThunder = [s levelForSoundKey:kSGSoundThunder];
        float lvlFire = [s levelForSoundKey:kSGSoundFireplace];
        float lvlWind = [s levelForSoundKey:kSGSoundWind];
        float lvlForest = [s levelForSoundKey:kSGSoundForest];
        float lvlOcean = [s levelForSoundKey:kSGSoundOcean];
        float lvlCafe = [s levelForSoundKey:kSGSoundCafe];
        float lvlTrain = [s levelForSoundKey:kSGSoundTrain];
        float lvlSoft = [s levelForSoundKey:kSGSoundSoftNoise];
        float lvlBrown = [s levelForSoundKey:kSGSoundBrownNoise];
        float lvlCrickets = [s levelForSoundKey:kSGSoundCrickets];
        float lvlCampfire = [s levelForSoundKey:kSGSoundCampfire];

        float fadeScale = 1.0f;
        if (s.sleepTimerFade && s.sleepTimerMinutes > 0 && s.sleepRemainingSeconds > 0.0 && s.sleepRemainingSeconds < 20.0) {
            fadeScale = MAX(0.0f, (float)(s.sleepRemainingSeconds / 20.0));
        }

        float gain = s.masterVolume * fadeScale * 0.22f;

        float *outL = (outputData->mNumberBuffers > 0) ? (float *)outputData->mBuffers[0].mData : NULL;
        float *outR = (outputData->mNumberBuffers > 1) ? (float *)outputData->mBuffers[1].mData : outL;

        for (AVAudioFrameCount i = 0; i < frameCount; i++) {
            double t = s.sampleCounter / sr;
            s.sampleCounter += 1.0;

            float wL = [s nextWhiteSample];
            float wR = [s nextWhiteSample];

            // Rain
            s.lpRainL = 0.86f * s.lpRainL + 0.14f * wL;
            s.lpRainR = 0.86f * s.lpRainR + 0.14f * wR;
            float rainL = s.lpRainL * lvlRain;
            float rainR = s.lpRainR * lvlRain;

            // Thunder
            if (s.thunderCooldown <= 0.0 && lvlThunder > 0.01f) {
                float rTrigger = fabsf([s nextWhiteSample]);
                if (rTrigger > 0.9994f) {
                    s.thunderEnv = 0.85f * lvlThunder;
                    s.thunderCooldown = 5.5 + (double)(rTrigger * 6.0f);
                }
            } else {
                s.thunderCooldown -= (1.0 / sr);
            }
            s.thunderEnv *= 0.99982f;
            float rumble = sin(2.0 * M_PI * 46.0 * t) * 0.6f + sin(2.0 * M_PI * 73.0 * t) * 0.4f;
            float thunderSample = rumble * s.thunderEnv;

            // Fireplace & Campfire crackle
            float pop = (fabsf([s nextWhiteSample]) > 0.9975f) ? ([s nextWhiteSample] * 0.65f) : 0.0f;
            float warmth = sin(2.0 * M_PI * 62.0 * t) * 0.08f;
            float fireL = (pop + warmth + wL * 0.05f) * lvlFire;
            float fireR = (pop * 0.8f + warmth + wR * 0.05f) * lvlFire;

            float campPop = (fabsf([s nextWhiteSample]) > 0.9965f) ? ([s nextWhiteSample] * 0.80f) : 0.0f;
            float campL = (campPop + wL * 0.06f) * lvlCampfire;
            float campR = (campPop * 0.9f + wR * 0.06f) * lvlCampfire;

            // Wind
            float windLfo = 0.5f + 0.5f * (float)sin(2.0 * M_PI * 0.11 * t);
            s.lpWindL = 0.96f * s.lpWindL + 0.04f * wL;
            s.lpWindR = 0.96f * s.lpWindR + 0.04f * wR;
            float windL = s.lpWindL * (0.4f + 0.6f * windLfo) * lvlWind;
            float windR = s.lpWindR * (0.4f + 0.6f * windLfo) * lvlWind;

            // Forest
            float birdMod = powf(MAX(0.0f, (float)sin(2.0 * M_PI * 0.37 * t)), 8.0f);
            float chirp = sin(2.0 * M_PI * (2400.0 + 600.0 * sin(2.0 * M_PI * 7.0 * t)) * t) * birdMod * 0.14f;
            float forestL = (chirp + s.lpRainL * 0.25f) * lvlForest;
            float forestR = (chirp * 0.7f + s.lpRainR * 0.25f) * lvlForest;

            // Ocean
            float waveSwash = 0.5f + 0.5f * (float)sin(2.0 * M_PI * 0.14 * t);
            s.lpOceanL = 0.95f * s.lpOceanL + 0.05f * wL;
            s.lpOceanR = 0.95f * s.lpOceanR + 0.05f * wR;
            float oceanL = s.lpOceanL * (0.25f + 0.75f * waveSwash) * lvlOcean;
            float oceanR = s.lpOceanR * (0.25f + 0.75f * waveSwash) * lvlOcean;

            // Cafe
            s.lpCafeL = 0.92f * s.lpCafeL + 0.08f * wL;
            s.lpCafeR = 0.92f * s.lpCafeR + 0.08f * wR;
            float cafeL = s.lpCafeL * 0.55f * lvlCafe;
            float cafeR = s.lpCafeR * 0.55f * lvlCafe;

            // Train
            float clackPulse = powf(MAX(0.0f, (float)sin(2.0 * M_PI * 1.9 * t)), 12.0f);
            s.lpTrainL = 0.94f * s.lpTrainL + 0.06f * wL;
            s.lpTrainR = 0.94f * s.lpTrainR + 0.06f * wR;
            float trainL = (s.lpTrainL * 0.45f + clackPulse * 0.22f * wL) * lvlTrain;
            float trainR = (s.lpTrainR * 0.45f + clackPulse * 0.22f * wR) * lvlTrain;

            // Soft noise & Brown noise
            s.lpSoftL = 0.80f * s.lpSoftL + 0.20f * wL;
            s.lpSoftR = 0.80f * s.lpSoftR + 0.20f * wR;
            float softL = s.lpSoftL * 0.45f * lvlSoft;
            float softR = s.lpSoftR * 0.45f * lvlSoft;

            s.lpBrownL = 0.985f * s.lpBrownL + 0.015f * wL;
            s.lpBrownR = 0.985f * s.lpBrownR + 0.015f * wR;
            float brownL = s.lpBrownL * 1.6f * lvlBrown;
            float brownR = s.lpBrownR * 1.6f * lvlBrown;

            // Night crickets
            float cricketGate = powf(MAX(0.0f, (float)sin(2.0 * M_PI * 3.2 * t)), 10.0f);
            float cricketTone = sin(2.0 * M_PI * 4150.0 * t) * cricketGate * 0.08f * lvlCrickets;

            float mixL = (rainL + thunderSample + fireL + campL + windL + forestL + oceanL + cafeL + trainL + softL + brownL + cricketTone) * gain;
            float mixR = (rainR + thunderSample + fireR + campR + windR + forestR + oceanR + cafeR + trainR + softR + brownR + cricketTone) * gain;

            if (outL) outL[i] = MAX(-0.95f, MIN(0.95f, mixL));
            if (outR) outR[i] = MAX(-0.95f, MIN(0.95f, mixR));
        }

        return noErr;
    }];

    self.sourceNode = node;
    [self.engine attachNode:node];
    [self.engine connect:node to:self.engine.mainMixerNode format:format];
}

- (void)startPlayback {
    [self buildAudioGraphIfNeeded];
    NSError *err = nil;
    AVAudioSession *session = [AVAudioSession sharedInstance];
    [session setCategory:AVAudioSessionCategoryPlayback
               withOptions:AVAudioSessionCategoryOptionMixWithOthers
                     error:&err];
    [session setActive:YES error:&err];

    if (!self.engine.isRunning) {
        [self.engine startAndReturnError:&err];
    }
    self.playing = YES;
    [self persistState];
    [self rescheduleSleepTimer];
}

- (void)stopPlayback {
    self.playing = NO;
    [self.sleepTimer invalidate];
    self.sleepTimer = nil;
    self.sleepRemainingSeconds = 0.0;
    [self persistState];
    if (self.engine.isRunning) {
        [self.engine pause];
    }
}

- (void)togglePlayPause {
    if (self.playing) {
        [self stopPlayback];
    } else {
        [self startPlayback];
    }
}

@end

// MARK: - Ambient Page ViewController

typedef NS_ENUM(NSInteger, SGAmbientSection) {
    SGAmbientSectionHeaderAndPresets = 0,
    SGAmbientSectionMaster = 1,
    SGAmbientSectionSounds = 2,
    SGAmbientSectionOptions = 3
};

@interface SGAmbientPageViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray<SGAmbientScenePreset *> *scenes;
@property (nonatomic, strong) NSArray<NSString *> *soundKeys;
@property (nonatomic, strong) UISlider *masterSlider;
@property (nonatomic, strong) NSMutableDictionary<NSString *, UISlider *> *soundSliders;
@end

@implementation SGAmbientPageViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = @"Ambient";
    self.view.backgroundColor = [UIColor blackColor];
    if (@available(iOS 13.0, *)) {
        self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    }

    self.scenes = [SGAmbientAudioEngine scenePresets];
    self.soundKeys = [SGAmbientAudioEngine allSoundKeys];
    self.soundSliders = [NSMutableDictionary dictionary];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [UIColor blackColor];
    self.tableView.separatorColor = [UIColor colorWithWhite:0.18 alpha:1.0];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.view addSubview:self.tableView];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [[SGAmbientAudioEngine sharedEngine] refreshFromDefaults];
    [self.tableView reloadData];
}

- (SGAmbientScenePreset *)currentScene {
    NSString *activeID = [SGAmbientAudioEngine sharedEngine].activeSceneID;
    for (SGAmbientScenePreset *p in self.scenes) {
        if ([p.identifier isEqualToString:activeID]) {
            return p;
        }
    }
    return self.scenes.firstObject;
}

- (void)heroPlayTapped:(UIButton *)sender {
    #pragma unused(sender)
    [[SGAmbientAudioEngine sharedEngine] togglePlayPause];
    [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:SGAmbientSectionHeaderAndPresets]
                   withRowAnimation:UITableViewRowAnimationNone];
}

- (void)pillTapped:(UIButton *)sender {
    NSUInteger idx = (NSUInteger)sender.tag;
    if (idx >= self.scenes.count) return;
    SGAmbientScenePreset *preset = self.scenes[idx];
    [[SGAmbientAudioEngine sharedEngine] applyScenePreset:preset autoPlay:YES];
    [self.tableView reloadData];
}

- (void)masterSliderChanged:(UISlider *)sender {
    float v = MAX(0.0f, MIN(1.0f, sender.value));
    [SGAmbientAudioEngine sharedEngine].masterVolume = v;
    NSIndexPath *ip = [NSIndexPath indexPathForRow:0 inSection:SGAmbientSectionMaster];
    UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:ip];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%d%%", (int)roundf(v * 100.0f)];
}

- (void)soundSliderChanged:(UISlider *)sender {
    NSUInteger idx = (NSUInteger)sender.tag;
    if (idx >= self.soundKeys.count) return;
    NSString *key = self.soundKeys[idx];
    float v = MAX(0.0f, MIN(1.0f, sender.value));
    [[SGAmbientAudioEngine sharedEngine] setLevel:v forSoundKey:key];

    NSIndexPath *ip = [NSIndexPath indexPathForRow:(NSInteger)idx inSection:SGAmbientSectionSounds];
    UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:ip];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%d%%", (int)roundf(v * 100.0f)];
}

- (void)optionSwitchChanged:(UISwitch *)sender {
    SGAmbientAudioEngine *engine = [SGAmbientAudioEngine sharedEngine];
    switch (sender.tag) {
        case 0: engine.showSwitchInPlayer = sender.isOn; break;
        case 1: engine.showHomeCard = sender.isOn; break;
        case 2: engine.lowerDuringLoudMusic = sender.isOn; break;
        case 3: engine.pauseForPodcasts = sender.isOn; break;
        case 4: engine.sleepTimerFade = sender.isOn; break;
        default: break;
    }
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setBool:engine.showSwitchInPlayer forKey:kSGAmbientOptPlayerSwitchKey];
    [d setBool:engine.showHomeCard forKey:kSGAmbientOptHomeCardKey];
    [d setBool:engine.lowerDuringLoudMusic forKey:kSGAmbientOptLowerMusicKey];
    [d setBool:engine.pauseForPodcasts forKey:kSGAmbientOptPausePodcastsKey];
    [d setBool:engine.sleepTimerFade forKey:kSGAmbientOptSleepFadeKey];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    #pragma unused(tableView)
    return 4;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    #pragma unused(tableView)
    switch (section) {
        case SGAmbientSectionMaster: return @"MASTER";
        case SGAmbientSectionSounds: return @"SOUNDS";
        case SGAmbientSectionOptions: return @"OPTIONS";
        default: return nil;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    #pragma unused(tableView)
    if (section == SGAmbientSectionOptions) {
        return @"Ambient mixes rain, fire, the sea and more into what you hear, beside your music or instead of it, from the player, a card on Home, or right here.";
    }
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    #pragma unused(tableView)
    switch (section) {
        case SGAmbientSectionHeaderAndPresets: return 2;
        case SGAmbientSectionMaster: return 2;
        case SGAmbientSectionSounds: return (NSInteger)self.soundKeys.count;
        case SGAmbientSectionOptions: return 5;
        default: return 0;
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    #pragma unused(tableView)
    if (indexPath.section == SGAmbientSectionHeaderAndPresets && indexPath.row == 0) {
        return 116.0;
    }
    if (indexPath.section == SGAmbientSectionHeaderAndPresets && indexPath.row == 1) {
        return 52.0;
    }
    if (indexPath.section == SGAmbientSectionSounds || (indexPath.section == SGAmbientSectionMaster && indexPath.row == 0)) {
        return 68.0;
    }
    if (indexPath.section == SGAmbientSectionOptions) {
        return 58.0;
    }
    return 48.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    SGAmbientAudioEngine *engine = [SGAmbientAudioEngine sharedEngine];
    UIColor *greenAccent = [UIColor colorWithRed:0.12 green:0.84 blue:0.38 alpha:1.0];

    if (indexPath.section == SGAmbientSectionHeaderAndPresets && indexPath.row == 0) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SGAmbientHeroCell"];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"SGAmbientHeroCell"];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.backgroundColor = [UIColor colorWithRed:0.08 green:0.15 blue:0.24 alpha:1.0];
            cell.layer.cornerRadius = 18.0;
            cell.clipsToBounds = YES;
        }
        for (UIView *sub in [cell.contentView.subviews copy]) {
            [sub removeFromSuperview];
        }

        SGAmbientScenePreset *scene = [self currentScene];

        UIImageView *iconView = [[UIImageView alloc] initWithFrame:CGRectMake(18, 34, 44, 44)];
        if (@available(iOS 13.0, *)) {
            iconView.image = [UIImage systemImageNamed:scene.symbolName];
        }
        iconView.tintColor = [UIColor whiteColor];
        iconView.contentMode = UIViewContentModeScaleAspectFit;
        [cell.contentView addSubview:iconView];

        UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(74, 20, 200, 28)];
        titleLbl.text = scene.title;
        titleLbl.textColor = [UIColor whiteColor];
        titleLbl.font = [UIFont boldSystemFontOfSize:22.0];
        [cell.contentView addSubview:titleLbl];

        UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectMake(74, 48, 210, 42)];
        subLbl.text = scene.subtitle;
        subLbl.textColor = [UIColor colorWithWhite:0.85 alpha:1.0];
        subLbl.font = [UIFont systemFontOfSize:14.0];
        subLbl.numberOfLines = 2;
        [cell.contentView addSubview:subLbl];

        UIButton *playBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        playBtn.frame = CGRectMake(CGRectGetWidth(tableView.bounds) - 96, 34, 48, 48);
        playBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.22];
        playBtn.layer.cornerRadius = 24.0;
        playBtn.tintColor = [UIColor whiteColor];
        if (@available(iOS 13.0, *)) {
            NSString *imgName = engine.isPlaying ? @"pause.fill" : @"play.fill";
            [playBtn setImage:[UIImage systemImageNamed:imgName] forState:UIControlStateNormal];
        } else {
            [playBtn setTitle:(engine.isPlaying ? @"||" : @">") forState:UIControlStateNormal];
        }
        [playBtn addTarget:self action:@selector(heroPlayTapped:) forControlEvents:UIControlEventTouchUpInside];
        [cell.contentView addSubview:playBtn];

        return cell;
    }

    if (indexPath.section == SGAmbientSectionHeaderAndPresets && indexPath.row == 1) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SGAmbientPillsCell"];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"SGAmbientPillsCell"];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.backgroundColor = [UIColor clearColor];
        }
        for (UIView *sub in [cell.contentView.subviews copy]) {
            [sub removeFromSuperview];
        }

        UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 4, CGRectGetWidth(tableView.bounds) - 32, 44)];
        scroll.showsHorizontalScrollIndicator = NO;

        CGFloat x = 0.0;
        for (NSUInteger i = 0; i < self.scenes.count; i++) {
            SGAmbientScenePreset *p = self.scenes[i];
            BOOL isSelected = [p.identifier isEqualToString:engine.activeSceneID];

            UIButton *pill = [UIButton buttonWithType:UIButtonTypeSystem];
            pill.tag = (NSInteger)i;
            [pill setTitle:[@"  " stringByAppendingString:p.title] forState:UIControlStateNormal];
            if (@available(iOS 13.0, *)) {
                [pill setImage:[UIImage systemImageNamed:p.symbolName] forState:UIControlStateNormal];
            }
            pill.titleLabel.font = [UIFont boldSystemFontOfSize:14.0];
            pill.tintColor = [UIColor whiteColor];
            [pill setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
            pill.backgroundColor = isSelected ? [UIColor colorWithWhite:0.24 alpha:1.0] : [UIColor colorWithWhite:0.12 alpha:1.0];
            pill.layer.cornerRadius = 18.0;
            [pill sizeToFit];
            CGFloat w = MAX(105.0, CGRectGetWidth(pill.bounds) + 24.0);
            pill.frame = CGRectMake(x, 4, w, 36.0);
            [pill addTarget:self action:@selector(pillTapped:) forControlEvents:UIControlEventTouchUpInside];
            [scroll addSubview:pill];
            x += w + 10.0;
        }
        scroll.contentSize = CGSizeMake(MAX(x, CGRectGetWidth(scroll.bounds)), 44);
        [cell.contentView addSubview:scroll];
        return cell;
    }

    if (indexPath.section == SGAmbientSectionMaster) {
        if (indexPath.row == 0) {
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SGAmbientMasterVolCell"];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"SGAmbientMasterVolCell"];
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
                cell.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1.0];
                cell.textLabel.textColor = [UIColor whiteColor];
                cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0];
                cell.detailTextLabel.textColor = [UIColor whiteColor];
                cell.detailTextLabel.font = [UIFont systemFontOfSize:15.0];
            }
            cell.textLabel.text = @"Ambient volume";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%d%%", (int)roundf(engine.masterVolume * 100.0f)];

            if (!self.masterSlider) {
                self.masterSlider = [[UISlider alloc] init];
                self.masterSlider.minimumValue = 0.0f;
                self.masterSlider.maximumValue = 1.0f;
                self.masterSlider.minimumTrackTintColor = greenAccent;
                [self.masterSlider addTarget:self action:@selector(masterSliderChanged:) forControlEvents:UIControlEventValueChanged];
            }
            self.masterSlider.value = engine.masterVolume;
            self.masterSlider.frame = CGRectMake(16, 36, CGRectGetWidth(tableView.bounds) - 64, 26);
            [cell.contentView addSubview:self.masterSlider];
            return cell;
        } else {
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SGAmbientSleepCell"];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"SGAmbientSleepCell"];
                cell.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1.0];
                cell.textLabel.textColor = [UIColor whiteColor];
                cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0];
                cell.detailTextLabel.textColor = [UIColor lightGrayColor];
            }
            cell.textLabel.text = @"Sleep timer fade";
            cell.detailTextLabel.text = (engine.sleepTimerMinutes > 0) ? [NSString stringWithFormat:@"%ld min", (long)engine.sleepTimerMinutes] : @"Set timer";
            return cell;
        }
    }

    if (indexPath.section == SGAmbientSectionSounds) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SGAmbientSoundRowCell"];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"SGAmbientSoundRowCell"];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1.0];
            cell.textLabel.textColor = [UIColor whiteColor];
            cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0];
            cell.detailTextLabel.textColor = [UIColor lightGrayColor];
            cell.detailTextLabel.font = [UIFont systemFontOfSize:15.0];
        }
        NSString *key = self.soundKeys[(NSUInteger)indexPath.row];
        float val = [engine levelForSoundKey:key];
        cell.textLabel.text = [SGAmbientAudioEngine displayNameForSoundKey:key];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%d%%", (int)roundf(val * 100.0f)];

        UISlider *slider = self.soundSliders[key];
        if (!slider) {
            slider = [[UISlider alloc] init];
            slider.tag = indexPath.row;
            slider.minimumValue = 0.0f;
            slider.maximumValue = 1.0f;
            slider.minimumTrackTintColor = greenAccent;
            [slider addTarget:self action:@selector(soundSliderChanged:) forControlEvents:UIControlEventValueChanged];
            [self.soundSliders setObject:slider forKey:key];
        }
        slider.tag = indexPath.row;
        slider.value = val;
        slider.frame = CGRectMake(16, 36, CGRectGetWidth(tableView.bounds) - 64, 26);
        [cell.contentView addSubview:slider];
        return cell;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SGAmbientOptionCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"SGAmbientOptionCell"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1.0];
        cell.textLabel.textColor = [UIColor whiteColor];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
        cell.detailTextLabel.textColor = [UIColor lightGrayColor];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.5];
        cell.detailTextLabel.numberOfLines = 2;
    }

    UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
    sw.onTintColor = greenAccent;
    sw.tag = indexPath.row;
    [sw addTarget:self action:@selector(optionSwitchChanged:) forControlEvents:UIControlEventValueChanged];

    switch (indexPath.row) {
        case 0:
            cell.textLabel.text = @"Show switch in player";
            cell.detailTextLabel.text = @"Quick Ambient pill in the player header";
            sw.on = engine.showSwitchInPlayer;
            break;
        case 1:
            cell.textLabel.text = @"Home card";
            cell.detailTextLabel.text = @"Show the Ambient bar at the top of Home";
            sw.on = engine.showHomeCard;
            break;
        case 2:
            cell.textLabel.text = @"Lower during loud music";
            cell.detailTextLabel.text = @"Softly lower Ambient volume while a song is playing";
            sw.on = engine.lowerDuringLoudMusic;
            break;
        case 3:
            cell.textLabel.text = @"Pause for podcasts";
            cell.detailTextLabel.text = @"Automatically pause Ambient while listening to an episode";
            sw.on = engine.pauseForPodcasts;
            break;
        default:
            cell.textLabel.text = @"Sleep timer fade";
            cell.detailTextLabel.text = @"Fade Ambient out smoothly when the sleep timer ends";
            sw.on = engine.sleepTimerFade;
            break;
    }

    cell.accessoryView = sw;
    return cell;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == SGAmbientSectionMaster && indexPath.row == 1) {
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Sleep Timer"
                                                                   message:@"Choose when to stop Ambient playback."
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
        NSArray<NSNumber *> *mins = @[@0, @15, @30, @45, @60];
        for (NSNumber *m in mins) {
            NSString *label = (m.integerValue == 0) ? @"Off" : [NSString stringWithFormat:@"%ld minutes", (long)m.integerValue];
            [ac addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                #pragma unused(action)
                [SGAmbientAudioEngine sharedEngine].sleepTimerMinutes = m.integerValue;
                [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
            }]];
        }
        [ac addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    }
}

@end

@implementation SGAmbientMenu

+ (UIViewController *)makePageViewController {
    return [[SGAmbientPageViewController alloc] init];
}

+ (void)refreshFromDefaults {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[SGAmbientAudioEngine sharedEngine] refreshFromDefaults];
    });
}

@end
