#include "rime_api.h"
#include <stdio.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <dlfcn.h>
static RimeApi *api;
static RimeSessionId s;
static int check(const char *keys,const char *expected,int limit) {
  api->clear_composition(s);
  api->simulate_key_sequence(s,keys);
  RIME_STRUCT(RimeContext,c);
  if (!api->get_context(s,&c)) return 1;
  int ok=0;
  printf("%s:",keys);
  for(int i=0;i<c.menu.num_candidates;i++){
    char *word=c.menu.candidates[i].text;
    printf(" %s",word);
    if(i<limit && !strcmp(word,expected)) ok=1;
  }
  puts(ok?" OK":" FAIL");
  api->free_context(&c);
  return !ok;
}
static int committed(const char *expected) {
  RIME_STRUCT(RimeCommit,c);
  if(!api->get_commit(s,&c)) return 1;
  int bad = strcmp(c.text,expected)!=0;
  printf("commit [%s] %s\n",c.text,bad?"FAIL":"OK");
  api->free_commit(&c);
  return bad;
}
int main(int argc,char**argv){
  if(argc!=4 || !dlopen(argv[3],RTLD_NOW|RTLD_GLOBAL)){fprintf(stderr,"%s\n",dlerror());return 2;}
  api=rime_get_api();
  RIME_STRUCT(RimeTraits,t);
  t.shared_data_dir=argv[1];t.user_data_dir=argv[2];
  t.app_name="rime.cadence";t.min_log_level=2;t.log_dir="";
  const char *modules[]={"default","lua",NULL};t.modules=modules;
  api->setup(&t);api->initialize(&t);
  api->start_maintenance(1);api->join_maintenance_thread();
  s=api->create_session();
  if(!s || !api->select_schema(s,"rime_ice"))return 2;
  int failures=check("nihao","你好",5);
  failures+=check("hzijie","直接",5);
  failures+=check("chatgpt","ChatGPT",1);
  failures+=check("githubcangku","GitHub仓库",1);
  failures+=check("github","GitHub",1);
  api->process_key(s,32,0);
  failures+=check("ca","仓库",2);
  if (getenv("CADENCE_OFFLINE_TEST")) {
    api->clear_composition(s);
    api->simulate_key_sequence(s,"ceshi");
    failures += api->process_key(s,'j',4) != 0;
    failures += api->process_key(s,'k',4) != 0;
    failures += api->process_key(s,0xff09,0) != 0;
    failures += api->process_key(s,0xff09,1) != 0;
    printf("host shortcuts: %s\n", failures ? "FAIL" : "OK");
    failures += !api->process_key(s,';',4);
    usleep(300000);
    failures += !api->process_key(s,';',4);
    RIME_STRUCT(RimeContext,c);
    api->get_context(s,&c);
    for (int i=0;i<c.menu.num_candidates;i++)
      printf("%s %s ",c.menu.candidates[i].text,c.menu.candidates[i].comment ?: "");
    puts("");
    failures += c.menu.num_candidates<2 || strcmp(c.menu.candidates[1].text,"离线样例")!=0;
    api->free_context(&c);
  }
  api->clear_composition(s);
  RIME_STRUCT(RimeCommit,pending);
  if(api->get_commit(s,&pending)) api->free_commit(&pending);
  api->process_key(s,0xffe1,1);
  api->process_key(s,0xffe1,1<<30);
  failures+=!api->get_option(s,"ascii_mode");
  failures+=check("pra","practice",2);
  RIME_STRUCT(RimeContext,preview);
  if(api->get_context(s,&preview)) {
    printf("preview %s cursor %d\n",preview.composition.preedit,preview.composition.cursor_pos);
    failures+=preview.composition.cursor_pos!=3;
    failures+=!preview.composition.preedit || strcmp(preview.composition.preedit,"practice")!=0;
    api->free_context(&preview);
  } else failures++;
  api->process_key(s,32,0);
  failures+=committed("pra ");
  failures+=check("gith","GitHub",2);
  failures+=check("progra","programming",5);
  failures+=check("deeps","DeepSeek",2);
  api->process_key(s,0xff53,0);
  failures+=committed("DeepSeek");
  api->simulate_key_sequence(s,"abc123.");
  failures+=committed("abc1");
  api->simulate_key_sequence(s,"myVar");
  api->process_key(s,32,0);
  failures+=committed("myVar ");
  failures+=check("HELL","HELLO",5);
  api->process_key(s,0xffe1,1);
  api->process_key(s,0xffe1,1<<30);
  failures+=api->get_option(s,"ascii_mode");
  failures+=committed("HELL");
  api->destroy_session(s);api->finalize();
  return failures;
}
