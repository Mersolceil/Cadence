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
    if(i && !strcmp(word,c.menu.candidates[i-1].text)) {
      printf(" 重复候选 %s",word);
      ok=0;
      break;
    }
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
  failures+=check("xiangliangshujuku","向量数据库",1);
  if(getenv("CADENCE_TEST_TWO_COLUMNS")) {
    failures+=check("hcy","合成样词",2);
    failures+=check("hcyc","合成样词",1);
  }
  RIME_STRUCT(RimeContext,grid);
  int keys[]={0,0xff54,0xff54,0xff53,0xff1b};
  int sizes[]={5,20,20,20,5}, indices[]={0,0,5,6,0};
  for(int j=0;j<5;j++){
    if(j) failures+=!api->process_key(s,keys[j],0);
    if(!api->get_context(s,&grid)) return 2;
    int breaks=0;
    for(int i=0;i<grid.menu.num_candidates;i++)
      if(grid.menu.candidates[i].comment && strchr(grid.menu.candidates[i].comment,'\n')) breaks++;
    printf("grid %d %d %d\n",grid.menu.num_candidates,grid.menu.highlighted_candidate_index,breaks);
    failures+=grid.menu.num_candidates!=sizes[j] || grid.menu.highlighted_candidate_index!=indices[j] || breaks!=sizes[j]/5-1;
    api->free_context(&grid);
  }
  failures+=check("hzijie","直接",5);
  failures+=check("tishici","提示词",1);
  failures+=check("daima","代码",1);
  api->process_key(s,32,0);
  failures+=committed("代码");
  failures+=check("she","审查",2);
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
  failures+=api->get_option(s,"ascii_mode");
  failures+=check("nihao","你好",5);
  // macOS can switch input sources between lock events. A single event
  // must never leave the Chinese session in ASCII mode.
  const int lockMasks[]={0,2,0,0,2,2};
  for(size_t pass=0;pass<sizeof(lockMasks)/sizeof(lockMasks[0]);pass++){
    api->clear_composition(s);
    int handled=api->process_key(s,0xffe5,lockMasks[pass]);
    int ascii=api->get_option(s,"ascii_mode");
    printf("CapsLock mask=%d handled=%d ascii=%d\n",lockMasks[pass],handled,ascii);
    failures+=handled || ascii;
    failures+=check("nihao","你好",5);
  }
  api->destroy_session(s);api->finalize();
  return failures;
}
