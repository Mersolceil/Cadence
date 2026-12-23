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
    api->process_key(s,'j',4);
    RIME_STRUCT(RimeContext,prompt);
    api->get_context(s,&prompt);
    const char *label = prompt.menu.num_candidates ? prompt.menu.candidates[0].comment : NULL;
    failures += !label || !strstr(label,"DeepSeek");
    printf("preview %s\n",label ?: "");
    api->free_context(&prompt);
    api->process_key(s,'k',4);
    usleep(300000);
    api->process_key(s,0xff09,0);
    RIME_STRUCT(RimeContext,c);
    api->get_context(s,&c);
    for (int i=0;i<c.menu.num_candidates;i++)
      printf("%s %s ",c.menu.candidates[i].text,c.menu.candidates[i].comment ?: "");
    puts("");
    failures += c.menu.num_candidates<2 || strcmp(c.menu.candidates[1].text,"离线样例")!=0;
    api->free_context(&c);
  }
  api->destroy_session(s);api->finalize();
  return failures;
}
