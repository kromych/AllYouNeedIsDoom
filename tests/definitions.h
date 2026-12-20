/* Compare actions by name. The linker chooses different addresses in each image. */
#define WEAPON_ACTIONS(X) \
    X(Light0) X(WeaponReady) X(Lower) X(Raise) X(Punch) X(ReFire) X(FirePistol) \
    X(Light1) X(FireShotgun) X(Light2) X(FireShotgun2) X(CheckReload) \
    X(OpenShotgun2) X(LoadShotgun2) X(CloseShotgun2) X(FireCGun) X(GunFlash) \
    X(FireMissile) X(Saw) X(FirePlasma) X(BFGsound) X(FireBFG)
#define ACTOR_ACTIONS(X) \
    X(BFGSpray) X(Explode) X(Pain) X(PlayerScream) X(Fall) X(XScream) \
    X(Look) X(Chase) X(FaceTarget) X(PosAttack) X(Scream) X(SPosAttack) \
    X(VileChase) X(VileStart) X(VileTarget) X(VileAttack) X(StartFire) \
    X(Fire) X(FireCrackle) X(Tracer) X(SkelWhoosh) X(SkelFist) X(SkelMissile) \
    X(FatRaise) X(FatAttack1) X(FatAttack2) X(FatAttack3) X(BossDeath) \
    X(CPosAttack) X(CPosRefire) X(TroopAttack) X(SargAttack) X(HeadAttack) \
    X(BruisAttack) X(SkullAttack) X(Metal) X(SpidRefire) X(BabyMetal) \
    X(BspiAttack) X(Hoof) X(CyberAttack) X(PainAttack) X(PainDie) X(KeenDie) \
    X(BrainPain) X(BrainScream) X(BrainDie) X(BrainAwake) X(BrainSpit) \
    X(SpawnSound) X(SpawnFly) X(BrainExplode)

#define DECLARE_WEAPON(name) extern void A_##name(player_t *, pspdef_t *);
#define DECLARE_ACTOR(name) extern void A_##name(mobj_t *);
WEAPON_ACTIONS(DECLARE_WEAPON)
ACTOR_ACTIONS(DECLARE_ACTOR)

#define ACTION(name) (actionf_v) A_##name,
static void definitions(void)
{
    static const actionf_v actions[] = {
        NULL, WEAPON_ACTIONS(ACTION) ACTOR_ACTIONS(ACTION)
    };
    for (int i=0; i<NUMSPRITES; ++i) {
        if (!sprnames[i] || strlen(sprnames[i]) != 4) exit(45);
        printf("sprite-name %i %s\n",i,sprnames[i]);
    }
    if (sprnames[NUMSPRITES]) exit(45);
    for (int i=0; i<NUMSTATES; ++i) {
        state_t *s=&states[i];
        size_t k=0;
        while (k<arrlen(actions) && s->action.acv!=actions[k]) ++k;
        if (k==arrlen(actions) || s->misc1 || s->misc2) exit(45);
        printf("state %i %i,%i,%i,%i,%i\n",i,s->sprite,s->frame,s->tics,(int)k,s->nextstate);
    }
    for (int i=0; i<NUMMOBJTYPES; ++i) {
        int fields[23];
        _Static_assert(sizeof(fields)==sizeof(mobjinfo_t),"actor fields");
        memcpy(fields,&mobjinfo[i],sizeof(fields));
        printf("actor-info %i ",i);
        for (int j=0; j<23; ++j) printf("%i%c",fields[j],j==22?'\n':',');
    }
}
#undef ACTION
#undef DECLARE_WEAPON
#undef DECLARE_ACTOR
#undef ACTOR_ACTIONS
#undef WEAPON_ACTIONS
