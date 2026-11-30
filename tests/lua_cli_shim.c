/* Test only: invoke real Lua 5.4 shared library in environments without lua binary. */
#include <stdio.h>
#include <stdint.h>
typedef struct lua_State lua_State;
extern lua_State *luaL_newstate(void);extern void luaL_openlibs(lua_State*);extern void lua_close(lua_State*);
extern void lua_createtable(lua_State*,int,int);extern const char *lua_pushstring(lua_State*,const char*);extern void lua_rawseti(lua_State*,int,int64_t);extern void lua_setglobal(lua_State*,const char*);
extern int luaL_loadfilex(lua_State*,const char*,const char*);extern int lua_pcallk(lua_State*,int,int,int,intptr_t,void*);extern const char *lua_tolstring(lua_State*,int,size_t*);
int main(int argc,char**argv){if(argc<2)return 2;lua_State*L=luaL_newstate();if(!L)return 2;luaL_openlibs(L);lua_createtable(L,argc,0);for(int i=1;i<argc;i++){lua_pushstring(L,argv[i]);lua_rawseti(L,-2,i-1);}lua_setglobal(L,"arg");int r=luaL_loadfilex(L,argv[1],NULL);if(!r)r=lua_pcallk(L,0,0,0,0,NULL);if(r)fprintf(stderr,"%s\n",lua_tolstring(L,-1,NULL));lua_close(L);return r?2:0;}
