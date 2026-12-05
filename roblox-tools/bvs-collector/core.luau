local Core={}
function Core.finite(v) return type(v)=="number" and v==v and math.abs(v)<1e15 end
function Core.new(http,clock,output)
    local self={http=http,clock=clock,output=output,rows={},first=1,last=0,sequence=0,acknowledged=0,bytes=0,lastSent=-10,
        maxBytes=2*1024*1024,maxRows=4096,maxPacket=12000,dropped=0,encodeErrors=0,fragmentSerial=0,nextEncode=-1}
    function self:emit(kind,data)
        if self.clock()<self.nextEncode then return nil end
        if self.bytes>=self.maxBytes or self.last-self.first+1>=self.maxRows then self.dropped+=1 return nil end
        local row={n=self.sequence+1,t=math.floor(self.clock()*1000)/1000,kind=kind,data=data}
        local ok,raw=pcall(self.http.JSONEncode,self.http,row)
        if not ok or type(raw)~="string" then self.encodeErrors+=1 self.nextEncode=self.clock()+5 return nil end
        if #raw>self.maxPacket-512 then
            local parts=math.ceil(#raw/3072)
            if #raw>512*1024 or self.bytes+#raw*2>self.maxBytes or self.last-self.first+parts>self.maxRows then
                self.dropped+=1
                return self:emit("oversize_gap",{originalKind=kind,id=type(data)=="table" and data.id or nil,bytes=#raw})
            end
            self.fragmentSerial+=1 local group=self.fragmentSerial local last
            for i=1,parts do
                last=self:emit("fragment",{group=group,part=i,parts=parts,data=Core.base64(raw:sub((i-1)*3072+1,i*3072))})
                if not last then return nil end
            end
            return last
        end
        self.sequence=row.n self.last+=1 self.rows[self.last]={row=row,raw=raw}
        self.bytes+=#raw
        return row.n
    end
    function self:ack(n)
        if not Core.finite(n) or n<self.acknowledged or n>self.sequence then return false end
        self.acknowledged=math.floor(n)
        while self.rows[self.first] and self.rows[self.first].row.n<=self.acknowledged do
            self.bytes-=#self.rows[self.first].raw self.rows[self.first]=nil self.first+=1
        end
        if self.first>self.last then self.rows={} self.first=1 self.last=0 end
        return true
    end
    function self:send(header,force)
        if self.sending or not force and self.clock()-self.lastSent<0.5 then return false end
        self.sending=true self.lastSent=self.clock()
        local fragments,total={},0
        for i=self.first,self.last do
            local item=self.rows[i]
            if not item or #fragments>=48 or total+#item.raw>self.maxPacket-768 then break end
            fragments[#fragments+1]=item.raw total+=#item.raw+1
        end
        header.ack=self.acknowledged header.latest=self.sequence header.backlog=self.last-self.first+1
        header.dropped=self.dropped header.encodeErrors=self.encodeErrors
        local ok=pcall(function()
            local outer=self.http:JSONEncode(header)
            local message=outer:sub(1,-2)..',"rows":['..table.concat(fragments,",")..']}'
            if #message>self.maxPacket then error("Packet bound exceeded") end
            self.output("[VEXED BVS CAPTURE] "..message)
        end)
        self.sending=false
        if not ok then self.lastSent=self.clock()+5 end
        return ok
    end
    return self
end
local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
function Core.base64(raw)
    local out=table.create(math.ceil(#raw/3))
    for i=1,#raw,3 do
        local a,b,c=raw:byte(i,i+2) b=b or 0 c=c or 0
        local n=a*65536+b*256+c
        out[#out+1]=alphabet:sub(math.floor(n/262144)%64+1,math.floor(n/262144)%64+1)
            ..alphabet:sub(math.floor(n/4096)%64+1,math.floor(n/4096)%64+1)
            ..(i+1<=#raw and alphabet:sub(math.floor(n/64)%64+1,math.floor(n/64)%64+1) or "=")
            ..(i+2<=#raw and alphabet:sub(n%64+1,n%64+1) or "=")
    end
    return table.concat(out)
end
return Core
